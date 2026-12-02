/// 方向性全文搜索与位置锚点（对应上游 `ui/book/searchContent/ContentSearchScope.kt`）
///
/// 解决两个真实问题：
/// 1. 「向下 / 向上」搜索必须按**当前阅读位置**裁剪章内命中，而不只是裁剪章节；
/// 2. 搜索坐标来自内容处理器（含标题），阅读器坐标来自排版（含标题、可能隐藏
///    标题、替换净化后文本可能变化），两边不能假定完全一致。锚点用
///    「SHA-256 指纹 + 前后文」定位，指纹一致时直接用偏移，不一致时用唯一
///    上下文匹配；匹配不唯一就放弃，绝不猜位置。
library;

import 'package:crypto/crypto.dart';
import 'package:legava/helpers/config/read_book_config.dart';
import 'package:legava/view_models/read/page/provider/chapter_title_parser.dart';

import 'content_search_scope.dart';
import 'search_result.dart';

/// 按排版方式重建「含标题」的搜索文本。
///
/// 上游 `directionalContentSearchText` 的直接移植：排版把标题拆成若干行后
/// 再拼正文，因此搜索文本也必须用同样的标题行，`queryIndexInChapter` 才能
/// 与阅读器锚点位置比较。
///
/// - [splitTitle]：是否拆分章节标题（`ReadBookConfig.splitChapterTitle`）
/// - [hideTitle]：是否隐藏标题（`titleMode == 2`，卷标题例外）
/// - [isVolume]：卷标题即使隐藏也要排版
///
/// 与上游的唯一差异：上游在标题为空时会补一段缩进，因为它的旧处理器
/// 会漏掉首段缩进。本端排版和内容处理器共用同一份 `textList`
/// （`chapter_provider` 直接取 `bookContent.textList`），不存在这个缺口，
/// 补缩进反而会让搜索坐标比排版多两个字符、锚点全部失配。
({String text, int titleLength}) directionalContentSearchText({
  required String content,
  required int titleLength,
  required String displayTitle,
  required bool splitTitle,
  required bool hideTitle,
  required bool isVolume,
}) {
  final List<String> lines;
  if (!hideTitle || isVolume || content.length == titleLength) {
    final split = ChapterTitleParser.split(
      displayTitle,
      enabled: splitTitle,
      isVolume: isVolume,
    );
    lines = split == null
        ? displayTitle
            .split('\n')
            .where((t) => t.trim().isNotEmpty)
            .toList(growable: false)
        : <String>[split.prefix, split.name];
  } else {
    lines = const <String>[];
  }

  final prefix = lines.isEmpty ? '' : '${lines.join('\n')}\n';
  final body = titleLength >= 0 && titleLength <= content.length
      ? content.substring(titleLength)
      : content;

  final buffer = StringBuffer(prefix);
  buffer.write(body);
  return (text: buffer.toString(), titleLength: prefix.length);
}

/// 阅读位置锚点：最多 96 个上下文字符，不会把整章塞进路由参数或结果列表。
class ContentSearchAnchor {
  const ContentSearchAnchor._({
    required this.chapterIndex,
    required this.inTitle,
    required this.position,
    required this.sourceLength,
    required this.sourceDigest,
    required this.before,
    required this.after,
  });

  final int chapterIndex;

  /// 锚点落在标题段还是正文段（两段分别做指纹）
  final bool inTitle;

  /// 段内偏移（不是整章偏移）
  final int position;

  /// 该段总长度；与当前段一致时指纹才有可比性
  final int sourceLength;

  /// 该段的 SHA-256（按 UTF-16 code unit 编码，与上游一致）
  final List<int> sourceDigest;

  /// 位置前最多 32 字符
  final String before;

  /// 位置后最多 64 字符
  final String after;

  /// 在当前文本中解析出整章偏移；无法可靠定位返回 null
  int? resolve(String text, int titleLength) =>
      ContentSearchText(chapterIndex, text, titleLength).resolve(this);

  /// 从排版后的整章文本捕获锚点（对应上游 `ContentSearchAnchor.capture`）
  static ContentSearchAnchor? capture({
    required int chapterIndex,
    required String text,
    required int titleLength,
    required int position,
  }) =>
      ContentSearchText(chapterIndex, text, titleLength).anchor(position);
}

/// 一个章节文本的锚点计算器。指纹按段惰性计算：一章几千个命中只算一次。
class ContentSearchText {
  ContentSearchText(this.chapterIndex, this.text, this.titleLength);

  final int chapterIndex;
  final String text;
  final int titleLength;

  bool get _valid => titleLength >= 0 && titleLength <= text.length;

  /// 排版会在正文末尾补一个段落分隔符，内容处理器不会；比较正文时要去掉
  late final int _bodyEnd =
      (text.length > titleLength && text.endsWith('\n'))
          ? text.length - 1
          : text.length;

  late final List<int> _titleDigest = _digest(0, titleLength);
  late final List<int> _bodyDigest = _digest(titleLength, _bodyEnd);

  ContentSearchAnchor? anchor(int position) {
    if (!_valid || position < 0 || position > text.length) return null;
    final inTitle = position < titleLength;
    final start = inTitle ? 0 : titleLength;
    final end = inTitle ? titleLength : _bodyEnd;
    final bounded = position > end ? end : position;
    final beforeStart = bounded - 32 < start ? start : bounded - 32;
    final afterEnd = bounded + 64 > end ? end : bounded + 64;
    return ContentSearchAnchor._(
      chapterIndex: chapterIndex,
      inTitle: inTitle,
      position: bounded - start,
      sourceLength: end - start,
      sourceDigest: inTitle ? _titleDigest : _bodyDigest,
      before: text.substring(beforeStart, bounded),
      after: text.substring(bounded, afterEnd),
    );
  }

  int? resolve(ContentSearchAnchor anchor) {
    if (!_valid || anchor.chapterIndex != chapterIndex) return null;
    final offset = anchor.inTitle ? 0 : titleLength;
    final end = anchor.inTitle ? titleLength : _bodyEnd;
    final digest = anchor.inTitle ? _titleDigest : _bodyDigest;
    if (end - offset == anchor.sourceLength &&
        _sameDigest(digest, anchor.sourceDigest)) {
      return offset + anchor.position;
    }

    final context = anchor.before + anchor.after;
    if (context.isEmpty) return null;
    final first = text.indexOf(context, offset);
    if (first < 0 || first + context.length > end) return null;
    // 文本变了还要求上下文唯一：重复段落上猜位置会让用户跳到错误的地方
    final second = text.indexOf(context, first + 1);
    if (second >= 0 && second + context.length <= end) return null;
    return first + anchor.before.length;
  }

  List<int> _digest(int start, int end) {
    final bytes = <int>[];
    for (var index = start; index < end; index++) {
      final code = text.codeUnitAt(index);
      bytes.add((code >> 8) & 0xFF);
      bytes.add(code & 0xFF);
    }
    return sha256.convert(bytes).bytes;
  }
}

bool _sameDigest(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// 按方向裁剪章内命中（对应上游 `selectContentSearchResults`）
///
/// [anchorPosition] 为空（锚点不属于本章 / 全书搜索）时不做章内过滤。
/// 「向上」保持上游语义：结果整体反转，越靠近阅读位置越先出现。
List<SearchResult> selectContentSearchResults(
  List<SearchResult> results,
  ContentSearchScope scope, {
  int? anchorPosition,
}) {
  final selected = (anchorPosition == null || scope == ContentSearchScope.all)
      ? results
      : results.where((result) {
          return scope == ContentSearchScope.up
              ? result.queryIndexInChapter <= anchorPosition
              : result.queryIndexInChapter >= anchorPosition;
        }).toList();

  return scope == ContentSearchScope.up
      ? selected.reversed.toList(growable: false)
      : selected;
}

/// 锚点失效：当前章节内容已变化且无法唯一确定阅读位置
class ContentSearchAnchorException implements Exception {
  const ContentSearchAnchorException();
}

/// 把搜索命中解析成阅读器坐标下的区间（对应上游 `resolveContentSearchMatch`）
///
/// 返回 null 表示无法可靠定位，调用方应提示用户重新搜索，而不是跳到猜测位置。
({int start, int length})? resolveContentSearchMatch(
  SearchResult result,
  String text,
  int titleLength,
) {
  final anchor = result.contentAnchor;
  if (anchor == null) return null;
  final position = anchor.resolve(text, titleLength);
  if (position == null) return null;

  // 与锚点使用同一正文终点（去掉排版专用的末尾分隔符）
  final content = text.length > titleLength && text.endsWith('\n')
      ? text.substring(0, text.length - 1)
      : text;

  if (result.isRegex) {
    for (final match in RegExp(result.query).allMatches(content, position)) {
      if (match.start == position && match.end > match.start) {
        return (start: position, length: match.end - match.start);
      }
      if (match.start > position) break;
    }
    return null;
  }
  if (!content.startsWith(result.query, position)) return null;
  return (start: position, length: result.query.length);
}

/// 当前排版配置下的方向性搜索参数，供 ViewModel 调用。
///
/// 集中在这里是为了让「排版怎么排标题」与「搜索怎么拼标题」只有一个来源。
({String text, int titleLength}) buildDirectionalSearchText({
  required String content,
  required int titleLength,
  required String displayTitle,
  required bool isVolume,
}) {
  final layoutConfig = ReadBookConfig.instance.config;
  return directionalContentSearchText(
    content: content,
    titleLength: titleLength,
    displayTitle: displayTitle,
    splitTitle: layoutConfig.splitChapterTitle,
    hideTitle: layoutConfig.titleMode == 2,
    isVolume: isVolume,
  );
}
