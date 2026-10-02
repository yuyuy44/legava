import 'package:legava/view_models/read/page/entities/text_line.dart';

/// 文本段落实体 - 对应原 Android 项目的 TextParagraph.kt
class TextParagraph {
  int num;
  final List<TextLine> textLines;

  TextParagraph({required this.num, List<TextLine>? textLines})
    : textLines = textLines ?? [];

  /// 段落文本（对应原项目 Line 8）
  String get text => textLines.map((line) => line.text).join('');

  /// 段落长度（对应原项目 Line 9）
  int get length => text.length;

  /// 第一行（对应原项目 Line 10）
  TextLine get firstLine => textLines.first;

  /// 最后一行（对应原项目 Line 11）
  TextLine get lastLine => textLines.last;

  /// 章节索引范围（对应原项目 Line 12）
  Iterable<int> get chapterIndices sync* {
    if (textLines.isEmpty) return;
    yield* Iterable.generate(
      lastLine.chapterPosition +
          lastLine.charSize -
          firstLine.chapterPosition +
          1,
      (i) => firstLine.chapterPosition + i,
    );
  }

  /// 章节位置（对应原项目 Line 13）
  int get chapterPosition => firstLine.chapterPosition;

  /// 真实序号（对应原项目 Line 14）
  int get realNum => firstLine.paragraphNum;

  /// 是否段落结束（对应原项目 Line 15）
  bool get isParagraphEnd => lastLine.isParagraphEnd;
}
