/// 章节标题解析（对应原项目 ChapterTitleParser.kt Line 1-19）
///
/// 把「第一章 标题名」拆成**序号**与**名称**两部分，供标题分两行排版：
/// 第一行显示「第一章」，第二行显示「标题名」。
library;

/// 章节标题解析器
class ChapterTitleParser {
  ChapterTitleParser._();

  static const _number = '[零〇一二三四五六七八九十百千万亿两0-9]+';

  /// 原项目用的是 `\p{Zs}`（Unicode 空格分隔符），Dart RegExp 不支持
  /// Unicode 属性转义，故显式列举：NBSP、各类表意/排版空格、全角空格
  static const _space = '[\\s\\u00A0\\u2000-\\u200A\\u202F\\u205F\\u3000]';

  static final RegExp _prefix = RegExp(
    '^((?:第$_number卷$_space*)?第$_number[章节回]|番外$_number)'
    '$_space+(.+)\$',
  );

  /// 拆分章节标题
  ///
  /// [enabled] 为 false、是卷标题、或标题本身含换行时返回 null。
  /// 标题不符合「序号 + 名称」格式时也返回 null，调用方回退到按换行拆分。
  static ({String prefix, String name})? split(
    String title, {
    required bool enabled,
    required bool isVolume,
  }) {
    if (!enabled || isVolume || title.contains('\n') || title.contains('\r')) {
      return null;
    }
    final match = _prefix.firstMatch(title);
    if (match == null) return null;
    final name = match.group(2)!.trim();
    if (name.isEmpty) return null;
    return (prefix: match.group(1)!.trim(), name: name);
  }
}
