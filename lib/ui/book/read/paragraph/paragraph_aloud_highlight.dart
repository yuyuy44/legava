import 'package:legava/ui/book/read/paragraph/paragraph_item.dart';

/// 当前朗读位置，限定到「书 + 章 + 完整显示项」
///
/// 对应原项目 `ParagraphAloudHighlight`。字段名 [chapterPosition] 是上游的
/// 历史命名，实际装的是**细粒度朗读游标** `readAloudChapterStart`，不是显示项
/// 起点；[textStart] 负责把它换算成段内 UTF-16 偏移。
class ParagraphAloudHighlight {
  final String bookUrl;
  final String chapterUrl;
  final String itemId;
  final int chapterPosition;

  const ParagraphAloudHighlight({
    required this.bookUrl,
    required this.chapterUrl,
    required this.itemId,
    required this.chapterPosition,
  });

  bool matchesChapter(String? bookUrl, String? chapterUrl) =>
      this.bookUrl == bookUrl && this.chapterUrl == chapterUrl;

  /// 剩余未读部分在本段文本内的起点（UTF-16 偏移）
  ///
  /// 返回 null 表示该项不该高亮（不是当前项、是图片、越界等）。
  int? textStart(ParagraphItem item) {
    if (item.id != itemId ||
        item.isImage ||
        item.text.isEmpty ||
        chapterPosition < 0) {
      return null;
    }
    final int? start;
    if (item.positionRanges.isEmpty) {
      final offset = chapterPosition - item.chapterPosition;
      start = (offset >= 0 && offset < item.text.length) ? offset : null;
    } else {
      int? found;
      for (final range in item.positionRanges) {
        if (range.textStart < 0 || range.textEnd > item.text.length) continue;
        final offset = chapterPosition - range.chapterStart;
        final length = range.textEnd - range.textStart;
        if (offset >= 0 && offset < length) {
          found = range.textStart + offset;
          break;
        }
      }
      start = found;
    }
    if (start == null) return null;

    // TTS 可能把 emoji 的任一 UTF-16 单元报成进度，落在低代理项时回退一位，
    // 保证高亮不会把字形切开。
    if (start > 0 &&
        _isLowSurrogate(item.text.codeUnitAt(start)) &&
        _isHighSurrogate(item.text.codeUnitAt(start - 1))) {
      return start - 1;
    }
    return start;
  }

  static bool _isLowSurrogate(int codeUnit) =>
      codeUnit >= 0xDC00 && codeUnit <= 0xDFFF;

  static bool _isHighSurrogate(int codeUnit) =>
      codeUnit >= 0xD800 && codeUnit <= 0xDBFF;

  @override
  bool operator ==(Object other) =>
      other is ParagraphAloudHighlight &&
      other.bookUrl == bookUrl &&
      other.chapterUrl == chapterUrl &&
      other.itemId == itemId &&
      other.chapterPosition == chapterPosition;

  @override
  int get hashCode => Object.hash(bookUrl, chapterUrl, itemId, chapterPosition);
}
