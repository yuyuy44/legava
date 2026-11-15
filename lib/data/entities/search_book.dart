import 'package:json_annotation/json_annotation.dart';
import 'dart:convert';
import 'dart:collection'; // LinkedHashSet
import 'package:legava/utils/app_i18n.dart';
import 'book.dart';
import '../../models/analyze_rule/rule_data_interface.dart';
import '../../constants/constants.dart';
import '../../utils/json_utils.dart';

part 'search_book.g.dart';

/// 搜索结果书籍实体类 - 对应原 Android 项目的 SearchBook.kt
@JsonSerializable()
class SearchBook with RuleDataInterface {
  // 书籍URL（主键）
  @JsonKey(name: 'book_url', defaultValue: '')
  String bookUrl;

  // 书源
  @JsonKey(name: 'origin', defaultValue: '')
  String origin;

  // 书源名称
  @JsonKey(name: 'origin_name', defaultValue: '')
  String originName;

  // 书籍类型（对应原项目 type: Int = BookType.text）
  @JsonKey(name: 'type', defaultValue: BookType.text)
  int type;

  // 书名
  @JsonKey(name: 'name', defaultValue: '')
  String name;

  // 作者
  @JsonKey(name: 'author', defaultValue: '')
  String author;

  // 分类
  @JsonKey(name: 'kind')
  String? kind;

  // 封面URL
  @JsonKey(name: 'cover_url')
  String? coverUrl;

  // 简介
  @JsonKey(name: 'intro')
  String? intro;

  // 字数
  @JsonKey(name: 'word_count')
  String? wordCount;

  // 最新章节标题
  @JsonKey(name: 'latest_chapter_title')
  String? latestChapterTitle;

  // 目录页URL
  @JsonKey(name: 'toc_url', defaultValue: '')
  String tocUrl;

  // 时间戳
  @JsonKey(name: 'time', defaultValue: 0)
  int time;

  // 自定义变量
  @JsonKey(name: 'variable')
  String? variable;

  // 书源排序
  @JsonKey(name: 'origin_order', defaultValue: 0)
  int originOrder;

  // 章节字数字符串
  @JsonKey(name: 'chapter_word_count_text')
  String? chapterWordCountText;

  // 章节字数
  @JsonKey(name: 'chapter_word_count', defaultValue: -1)
  int chapterWordCount;

  // 响应时间
  @JsonKey(name: 'respond_time', defaultValue: -1)
  int respondTime;

  // 详情页HTML（用于调试和缓存）
  @JsonKey(name: 'info_html', includeFromJson: false, includeToJson: false)
  String? infoHtml;

  // 目录页HTML（用于调试和缓存，对应原项目 tocHtml）
  @JsonKey(name: 'toc_html', includeFromJson: false, includeToJson: false)
  String? tocHtml;

  SearchBook({
    this.bookUrl = '',
    this.origin = '',
    this.originName = '',
    this.type = BookType.text,
    this.name = '',
    this.author = '',
    this.kind,
    this.coverUrl,
    this.intro,
    this.wordCount,
    this.latestChapterTitle,
    this.tocUrl = '',
    this.time = 0,
    this.variable,
    this.originOrder = 0,
    this.chapterWordCountText,
    this.chapterWordCount = -1,
    this.respondTime = -1,
    this.infoHtml,
    this.tocHtml,
  });

  factory SearchBook.fromJson(Map<String, dynamic> json) =>
      _$SearchBookFromJson(JsonUtils.camelToSnakeKeys(json));
  Map<String, dynamic> toJson() => _$SearchBookToJson(this);

  /// 转换为 Book 对象
  Book toBook() {
    final book = Book(
      bookUrl: bookUrl,
      origin: origin,
      originName: originName,
      name: name,
      author: author,
      kind: kind,
      coverUrl: coverUrl,
      intro: intro,
      type: type,
      tocUrl: tocUrl,
      wordCount: wordCount,
      latestChapterTitle: latestChapterTitle,
      variable: variable,
      originOrder: originOrder,
    );
    book.infoHtml = infoHtml;
    book.tocHtml = tocHtml;
    return book;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SearchBook && other.bookUrl == bookUrl;
  }

  @override
  int get hashCode => bookUrl.hashCode;

  /// 比较运算符（按书源排序）
  int compareTo(SearchBook other) {
    return other.originOrder - originOrder;
  }

  SearchBook copyWith({
    String? bookUrl,
    String? origin,
    String? originName,
    int? type,
    String? name,
    String? author,
    String? kind,
    String? coverUrl,
    String? intro,
    String? wordCount,
    String? latestChapterTitle,
    String? tocUrl,
    int? time,
    String? variable,
    int? originOrder,
    String? chapterWordCountText,
    int? chapterWordCount,
    int? respondTime,
    String? infoHtml,
    String? tocHtml,
  }) {
    return SearchBook(
      bookUrl: bookUrl ?? this.bookUrl,
      origin: origin ?? this.origin,
      originName: originName ?? this.originName,
      type: type ?? this.type,
      name: name ?? this.name,
      author: author ?? this.author,
      kind: kind ?? this.kind,
      coverUrl: coverUrl ?? this.coverUrl,
      intro: intro ?? this.intro,
      wordCount: wordCount ?? this.wordCount,
      latestChapterTitle: latestChapterTitle ?? this.latestChapterTitle,
      tocUrl: tocUrl ?? this.tocUrl,
      time: time ?? this.time,
      variable: variable ?? this.variable,
      originOrder: originOrder ?? this.originOrder,
      chapterWordCountText: chapterWordCountText ?? this.chapterWordCountText,
      chapterWordCount: chapterWordCount ?? this.chapterWordCount,
      respondTime: respondTime ?? this.respondTime,
      infoHtml: infoHtml ?? this.infoHtml,
      tocHtml: tocHtml ?? this.tocHtml,
    );
  }

  // ==================== RuleDataInterface 实现 ====================

  String getRule() {
    // 返回书籍URL作为规则标识
    return bookUrl;
  }

  dynamic getSource() {
    // 返回自身作为数据源
    return this;
  }

  /// 获取变量映射表（懒加载）
  Map<String, String>? _variableMap;

  @override
  Map<String, String> get variableMap {
    if (_variableMap == null) {
      if (variable != null && variable!.isNotEmpty) {
        try {
          _variableMap = Map<String, String>.from(jsonDecode(variable!) as Map);
        } catch (e) {
          _variableMap = {};
        }
      } else {
        _variableMap = {};
      }
    }
    return _variableMap!;
  }

  @override
  bool putVariable(String key, String? value) {
    final keyExist = variableMap.containsKey(key);

    if (value == null || value.isEmpty) {
      variableMap.remove(key);
    } else {
      variableMap[key] = value;
    }
    variable = jsonEncode(variableMap);

    return keyExist;
  }

  @override
  String getVariable(String key) {
    return variableMap[key] ?? '';
  }

  /// 保存大变量（对应原项目 putBigVariable）
  @override
  void putBigVariable(String key, String? value) {
    // SearchBook 不需要大变量存储
  }

  /// 获取大变量（对应原项目 getBigVariable）
  @override
  String? getBigVariable(String key) {
    // SearchBook 不需要大变量存储
    return null;
  }

  // ==================== 原项目其他方法 ====================

  /// 多书源集合（对应原项目 origins，使用 LinkedHashSet 保持插入顺序）
  LinkedHashSet<String>? _origins;

  /// 获取多书源集合（懒加载，对应原项目 `LinkedHashSet<String>` by lazy）
  LinkedHashSet<String> get origins {
    _origins ??= LinkedHashSet<String>.from([origin]);
    return _origins!;
  }

  /// 添加书源（对应原项目 addOrigin）
  void addOrigin(String newOrigin) {
    origins.add(newOrigin);
  }

  /// 获取显示最新章节标题（对应原项目 getDisplayLastChapterTitle）
  String getDisplayLastChapterTitle() {
    if (latestChapterTitle != null && latestChapterTitle!.isNotEmpty) {
      return latestChapterTitle!;
    }
    return AppI18n.t('no_latest_chapter');
  }

  /// 修剪简介（对应原项目 trimIntro）
  ///
  /// 注意：原项目使用 Context.getString()，Flutter 中需要传入本地化字符串
  /// [nullIntroText] 简介为空时的提示文本
  /// [introFormat] 简介格式化模板，默认为 "简介: %s"
  String trimIntro({
    String? nullIntroText,
    String? introFormat,
  }) {
    nullIntroText ??= AppI18n.t('intro_empty');
    introFormat ??= AppI18n.t('intro_format');
    final trimmedIntro = intro?.trim();
    if (trimmedIntro == null || trimmedIntro.isEmpty) {
      return nullIntroText;
    }
    return AppI18n.format(introFormat, [trimmedIntro]);
  }

  /// 释放HTML数据（对应原项目 releaseHtmlData）
  void releaseHtmlData() {
    infoHtml = null;
    tocHtml = null;
  }

  /// 生成主键字符串（对应原项目 primaryStr）
  String primaryStr() {
    return origin + bookUrl;
  }

  /// 检查是否为相同的本地书籍类型（对应原项目 sameBookTypeLocal）
  bool sameBookTypeLocal(int bookType) {
    return (type & BookType.allBookTypeLocal) ==
        (bookType & BookType.allBookTypeLocal);
  }

  /// 获取分类列表（对应原项目 BaseBook.getKindList）
  ///
  /// 对齐原项目逻辑：kind 字段按逗号和换行符分割，过滤空白项
  List<String> getKindList() {
    final kindList = <String>[];

    // 添加字数
    if (wordCount != null && wordCount!.isNotEmpty) {
      kindList.add(wordCount!);
    }

    // 分割 kind（支持逗号和换行符分隔，对应原项目 splitNotBlank(",", "\n")）
    //
    // 注意：原项目 splitNotBlank 是 .map { it.trim() }.filterNot { it.isBlank() }，
    // 即**先 trim 再过滤**——加进列表的是 trim 过的结果。
    // 改前只在 where 里 trim（仅用于判空），加进去的是未 trim 的原串，
    // `kind = "玄幻, 奇幻"` 会得到 `["玄幻", " 奇幻"]`（带前导空格）。
    if (kind != null && kind!.isNotEmpty) {
      final kinds = kind!
          .split(AppPattern.kindSplitRegex)
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList();
      kindList.addAll(kinds);
    }

    return kindList;
  }
}
