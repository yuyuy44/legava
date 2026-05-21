import 'column/text_column.dart';
import 'text_page.dart';
import 'text_paragraph.dart';

/// 文本章节实体 - 对应原 Android 项目的 TextChapter.kt
class TextChapter {
  final dynamic chapter; // BookChapter
  final int position;
  final String title;
  final int chaptersSize;
  final bool sameTitleRemoved;
  final bool isVip;
  final bool isPay;
  final List<dynamic>? effectiveReplaceRules; // ReplaceRule

  final List<TextPage> textPages;

  // 计算属性
  List<TextPage> get pages => textPages;
  int get pageSize => pages.length;
  int get lastIndex => pages.isNotEmpty ? pages.length - 1 : -1;
  int get lastReadLength => getReadLength(lastIndex);

  TextPage? get lastPage => pages.isNotEmpty ? pages.last : null;

  bool isCompleted = false;

  /// 段落列表（对应原项目 Line 60-83）
  List<TextParagraph> get paragraphs {
    final paragraphs = <TextParagraph>[];
    for (int i = 0; i < pages.length; i++) {
      final lines = pages[i].lines;
      for (int a = 0; a < lines.length; a++) {
        final line = lines[a];
        if (line.paragraphNum <= 0) continue;
        if (paragraphs.length <= line.paragraphNum - 1) {
          while (paragraphs.length <= line.paragraphNum - 1) {
            paragraphs.add(TextParagraph(num: paragraphs.length + 1));
          }
        }
        paragraphs[line.paragraphNum - 1].textLines.add(line);
      }
    }
    return paragraphs;
  }

  /// 页面段落列表（对应原项目 Line 64-95）
  List<TextParagraph> get pageParagraphs {
    final paragraphs = <TextParagraph>[];
    for (int i = 0; i < pages.length; i++) {
      paragraphs.addAll(pages[i].paragraphs);
    }
    for (int i = 0; i < paragraphs.length; i++) {
      paragraphs[i].num = i + 1;
    }
    return paragraphs;
  }

  TextChapter({
    required this.chapter,
    required this.position,
    required this.title,
    required this.chaptersSize,
    this.sameTitleRemoved = false,
    this.isVip = false,
    this.isPay = false,
    this.effectiveReplaceRules,
    List<TextPage>? textPages,
  }) : textPages = textPages ?? [];

  /// 获取指定页（对应原项目 Line 40-42）
  TextPage? getPage(int index) {
    if (index >= 0 && index < pages.length) {
      return pages[index];
    }
    return null;
  }

  /// 根据阅读位置获取页（对应原项目 Line 44-46）
  TextPage? getPageByReadPos(int readPos) {
    return getPage(getPageIndexByCharIndex(readPos));
  }

  /// 获取阅读长度（对应原项目 Line 102-112）
  int getReadLength(int index) {
    var length = 0;
    for (int i = 0; i <= index && i < pages.length; i++) {
      length += pages[i].charSize;
    }
    return length;
  }

  /// 检查是否为最后一页索引（对应原项目 Line 101-103）
  bool isLastIndex(int index) {
    return isCompleted && index >= pages.length - 1;
  }

  /// 检查是否为当前章节的最后一页索引（对应原项目 Line 105-107）
  bool isLastIndexCurrent(int index) {
    return index >= pages.length - 1;
  }

  /// 清除全文搜索高亮（对应原项目 TextChapter.clearSearchResult）
  void clearSearchResult() {
    for (final page in pages) {
      page.searchResult.clear();
      for (final line in page.lines) {
        for (final column in line.columns) {
          if (column is TextColumn) {
            column.isSearchResult = false;
          }
        }
      }
    }
  }

  /// 根据字符索引获取页索引（对应原项目 Line 114-127）
  int getPageIndexByCharIndex(int charIndex) {
    var start = 0;
    for (int i = 0; i < pages.length; i++) {
      final page = pages[i];
      final end = start + page.charSize;
      if (charIndex >= start && charIndex < end) {
        return i;
      }
      start = end;
    }
    return pages.isNotEmpty ? pages.length - 1 : 0;
  }

  /// 添加页（对应原项目 Line 129-132）
  void addPage(TextPage page) {
    page.textChapter = this;
    textPages.add(page);
  }

  /// 判断是否包含位置（对应原项目 Line 134-139）
  bool containPos(int chapterPos) {
    if (pages.isEmpty) return false;
    final firstPage = pages.first;
    final startPos = firstPage.chapterPosition;
    final lastPage = pages.last;
    final endPos = lastPage.chapterPosition + lastPage.charSize;
    return chapterPos >= startPos && chapterPos < endPos;
  }

  static final TextChapter emptyTextChapter = TextChapter(
    chapter: null,
    position: 0,
    title: '',
    chaptersSize: 0,
  );
}
