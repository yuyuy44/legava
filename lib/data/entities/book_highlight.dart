/// 正文标注（手动划线）
///
/// 对应原项目: data/entities/BookHighlight.kt
///
/// 关键概念：**标注存的是布局位置（含标题），而规则匹配用的是正文位置。**
/// 两者靠 [layoutTitleLength] 换算，详见 [bodyStart]。
library;

import 'dart:convert';

import 'package:legava/helpers/highlight/highlight_style.dart'; // HighlightStyle

/// 正文标注
class BookHighlight {
  BookHighlight({
    required this.time,
    this.bookUrl = '',
    this.chapterUrl = '',
    this.bookName = '',
    this.bookAuthor = '',
    this.chapterIndex = 0,
    this.chapterPos = 0,
    this.chapterPosEnd = 0,
    this.layoutTitleLength = unknownTitleLength,
    this.chapterName = '',
    this.bookText = '',
    this.style = '',
    this.note = '',
  });

  /// 未知标题长度
  static const int unknownTitleLength = -1;

  /// 创建时间（主键）
  final int time;

  String bookUrl;
  String chapterUrl;
  String bookName;
  String bookAuthor;
  int chapterIndex;

  /// 起始位置（**布局坐标**，含标题）
  int chapterPos;

  /// 结束位置（布局坐标，不含）
  int chapterPosEnd;

  /// 创建时的标题长度，[unknownTitleLength] 表示未知
  int layoutTitleLength;

  String chapterName;
  String bookText;

  /// 样式 JSON
  String style;
  String note;

  HighlightStyle? _styleValue;
  String? _styleKey;

  /// 解析后的样式（对应原项目 styleObj）
  HighlightStyle styleObj() {
    if (_styleKey == style && _styleValue != null) return _styleValue!;
    final parsed = _parseStyle(style).normalized();
    _styleKey = style;
    _styleValue = parsed;
    return parsed;
  }

  /// 写入样式（对应原项目 applyStyle）
  void applyStyle(HighlightStyle value) {
    final normalized = value.normalized();
    style = jsonEncode(normalized.toJson());
    _styleKey = style;
    _styleValue = normalized;
  }

  /// 补齐归属书本/章节（对应原项目 bindLegacyOwner）
  ///
  /// 旧备份里的标注可能没有 bookUrl / chapterUrl，导入时由调用方补上；
  /// 已有值则不动，避免误改归属。
  void bindLegacyOwner(String ownerBookUrl, String ownerChapterUrl) {
    if (bookUrl.trim().isEmpty) bookUrl = ownerBookUrl;
    if (chapterUrl.trim().isEmpty) chapterUrl = ownerChapterUrl;
  }

  /// 把布局坐标换算成**正文内**的起点（对应原项目 bodyStart）
  int bodyStart(int currentTitleLength) =>
      _bodyPosition(chapterPos, currentTitleLength);

  /// 把布局坐标换算成**正文内**的终点（对应原项目 bodyEnd）
  int bodyEnd(int currentTitleLength) =>
      _bodyPosition(chapterPosEnd, currentTitleLength);

  /// 记录创建时的标题长度（对应原项目 pinLayoutTitleLength）
  ///
  /// 只记一次。之后再排版时标题长度可能变了（比如改了标题字号），但标注
  /// 必须仍然落在它当初圈定的那段正文上——所以要钉住创建时的值。
  /// 返回是否真的写入了。
  bool pinLayoutTitleLength(int currentTitleLength) {
    if (layoutTitleLength >= 0 || currentTitleLength < 0) return false;
    layoutTitleLength = currentTitleLength;
    return true;
  }

  int _bodyPosition(int layoutPosition, int currentTitleLength) {
    final titleLength = layoutTitleLength >= 0
        ? layoutTitleLength
        : (currentTitleLength < 0 ? 0 : currentTitleLength);
    final value = layoutPosition - titleLength;
    return value < 0 ? 0 : value;
  }

  Map<String, dynamic> toJson() => {
        'time': time,
        'bookUrl': bookUrl,
        'chapterUrl': chapterUrl,
        'bookName': bookName,
        'bookAuthor': bookAuthor,
        'chapterIndex': chapterIndex,
        'chapterPos': chapterPos,
        'chapterPosEnd': chapterPosEnd,
        'layoutTitleLength': layoutTitleLength,
        'chapterName': chapterName,
        'bookText': bookText,
        'style': style,
        'note': note,
      };

  factory BookHighlight.fromJson(Map<String, dynamic> json) => BookHighlight(
        time: json['time'] as int? ?? 0,
        bookUrl: json['bookUrl'] as String? ?? '',
        chapterUrl: json['chapterUrl'] as String? ?? '',
        bookName: json['bookName'] as String? ?? '',
        bookAuthor: json['bookAuthor'] as String? ?? '',
        chapterIndex: json['chapterIndex'] as int? ?? 0,
        chapterPos: json['chapterPos'] as int? ?? 0,
        chapterPosEnd: json['chapterPosEnd'] as int? ?? 0,
        layoutTitleLength:
            json['layoutTitleLength'] as int? ?? unknownTitleLength,
        chapterName: json['chapterName'] as String? ?? '',
        bookText: json['bookText'] as String? ?? '',
        style: json['style'] as String? ?? '',
        note: json['note'] as String? ?? '',
      );

  @override
  bool operator ==(Object other) =>
      other is BookHighlight && other.time == time;

  @override
  int get hashCode => time.hashCode;
}

/// 解析样式 JSON：坏数据退回默认样式，不抛异常
HighlightStyle _parseStyle(String source) {
  if (source.trim().isEmpty) return const HighlightStyle();
  try {
    final decoded = jsonDecode(source);
    if (decoded is Map<String, dynamic>) {
      return HighlightStyle.fromJson(decoded);
    }
    return const HighlightStyle();
  } catch (_) {
    return const HighlightStyle();
  }
}
