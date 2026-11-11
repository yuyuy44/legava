import 'package:legava/view_models/read/page/entities/text_page.dart';
import 'package:legava/view_models/read/page/entities/text_paragraph.dart';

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

  /// 排版后的标题长度（含标题行换行）。
  ///
  /// 排版坐标（page/line.chapterPosition）包含标题，而内容处理器的搜索文本
  /// 也把标题算进来；全文搜索的位置锚点必须用同一个坐标系，否则每次跳转
  /// 都会整体偏移标题长度。
  final int layoutTitleLength;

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
    this.layoutTitleLength = 0,
    List<TextPage>? textPages,
  }) : textPages = textPages ?? [] {
    // 反向引用必须在构造时建立。
    //
    // 页面需要知道“自己属于哪个 TextChapter”：PageView 的 DataSource、
    // 书签/标注、朗读和滚动模式取下一页都依赖 `TextPage.textChapter`。
    // ChapterProvider 构造 TextChapter 时直接传 textPages 列表（而不是逐页
    // 调 addPage）。此前只有经过 TextPageFactory.curPage 级联赋值的当前页
    // 才有反向引用，其余页面（nextPage/prevPage、预加载、直接 getPage 取得
    // 的页）仍指向 emptyTextChapter，滚动翻到短页或章节边界时会按错误章节
    // 计算页码/偏移，表现为正文空白。
    for (final page in this.textPages) {
      page.textChapter = this;
    }
  }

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

  /// 获取阅读长度（对应原项目 TextChapter.getReadLength Line 113-124）
  ///
  /// 返回指定页面的起始字符位置（即该页面第一行的 chapterPosition）
  /// 对应原项目: pages[min(pageIndex, lastIndex)].chapterPosition
  int getReadLength(int pageIndex) {
    if (pageIndex < 0) return 0;
    if (pages.isEmpty) return 0;
    final clampedIndex = pageIndex.clamp(0, pages.length - 1);
    return pages[clampedIndex].chapterPosition;
  }

  /// 下一页位置（对应原项目 TextChapter.getNextPageLength Line 130-136）
  ///
  /// [length] 当前页面文字在章节中的位置
  /// 返回下一页位置，如果没有下一页返回 -1
  int getNextPageLength(int length) {
    final pageIndex = getPageIndexByCharIndex(length);
    if (pageIndex + 1 >= pageSize) {
      return -1;
    }
    return getReadLength(pageIndex + 1);
  }

  /// 上一页位置（对应原项目 TextChapter.getPrevPageLength Line 142-148）
  ///
  /// [length] 当前页面文字在章节中的位置
  /// 返回上一页位置，如果没有上一页返回 -1
  int getPrevPageLength(int length) {
    final pageIndex = getPageIndexByCharIndex(length);
    if (pageIndex - 1 < 0) {
      return -1;
    }
    return getReadLength(pageIndex - 1);
  }

  /// 获取内容（对应原项目 TextChapter.getContent Line 153-159）
  ///
  /// 返回所有页面的文本拼接
  String getContent() {
    final sb = StringBuffer();
    for (final page in pages) {
      sb.write(page.text);
    }
    return sb.toString();
  }

  /// 获取未读文字（对应原项目 TextChapter.getUnRead Line 164-172）
  ///
  /// [pageIndex] 起始页索引
  /// 返回从指定页开始到最后的未读文本
  String getUnRead(int pageIndex) {
    final sb = StringBuffer();
    if (pages.isNotEmpty) {
      for (int index = pageIndex; index <= lastIndex; index++) {
        sb.write(pages[index].text);
      }
    }
    return sb.toString();
  }

  /// 检查是否为最后一页索引（对应原项目 Line 101-103）
  bool isLastIndex(int index) {
    return isCompleted && index >= pages.length - 1;
  }

  /// 检查是否为当前章节的最后一页索引（对应原项目 Line 105-107）
  bool isLastIndexCurrent(int index) {
    return index >= pages.length - 1;
  }

  /// 清除全文搜索高亮（对应原项目 TextChapter.clearSearchResult Line 257-266）
  ///
  /// 遍历每页的 searchResult 集合，清除列的 selected 和 isSearchResult，然后清空集合
  void clearSearchResult() {
    for (final page in pages) {
      for (final column in page.searchResult) {
        column.selected = false;
        column.isSearchResult = false;
      }
      page.searchResult.clear();
    }
  }

  /// 获取需要朗读的文本（对应原项目 TextChapter.getNeedReadAloud Line 180-196）
  ///
  /// [pageIndex] 起始页索引
  /// [pageSplit] 是否分页朗读
  /// [startPos] 从当前页什么地方开始朗读
  /// [pageEndIndex] 结束页索引（默认为最后一页）
  String getNeedReadAloud({
    int pageIndex = 0,
    bool pageSplit = false,
    int startPos = 0,
    int? pageEndIndex,
  }) {
    final endIdx = pageEndIndex ?? (pages.isNotEmpty ? pages.length - 1 : 0);
    final sb = StringBuffer();
    if (pages.isNotEmpty) {
      for (
        int index = pageIndex;
        index <= endIdx && index < pages.length;
        index++
      ) {
        sb.write(pages[index].text);
        if (pageSplit && !sb.toString().endsWith('\n')) {
          sb.write('\n');
        }
      }
    }
    final text = sb.toString();
    if (startPos > 0 && startPos < text.length) {
      return text.substring(startPos);
    }
    return text;
  }

  /// 获取段落数（对应原项目 TextChapter.getParagraphNum Line 198-209）
  ///
  /// [position] 字符位置
  /// [pageSplit] 是否分页
  int getParagraphNum(int position, bool pageSplit) {
    final paragraphs = getParagraphs(pageSplit);
    for (final paragraph in paragraphs) {
      if (paragraph.chapterIndices.contains(position)) {
        return paragraph.num;
      }
    }
    return -1;
  }

  /// 获取段落列表（对应原项目 TextChapter.getParagraphs Line 211-217）
  ///
  /// [pageSplit] 是否分页
  List<TextParagraph> getParagraphs(bool pageSplit) {
    if (pageSplit) {
      return isCompleted ? pageParagraphs : _pageParagraphsInternal;
    } else {
      return isCompleted ? paragraphs : _paragraphsInternal;
    }
  }

  /// 获取最后一段的位置（对应原项目 TextChapter.getLastParagraphPosition Line 219-221）
  int getLastParagraphPosition() {
    return pageParagraphs.last.chapterPosition;
  }

  /// 内部段落列表（未完成排版时使用）
  List<TextParagraph> get _paragraphsInternal => paragraphs;

  /// 内部页面段落列表（未完成排版时使用）
  List<TextParagraph> get _pageParagraphsInternal => pageParagraphs;

  /// 根据字符索引获取页索引（对应原项目 TextChapter.getPageIndexByCharIndex Line 226-255）
  ///
  /// 使用 fastBinarySearchBy 二分搜索 chapterPosition
  int getPageIndexByCharIndex(int charIndex) {
    final pageSize = pages.length;
    if (pageSize == 0) {
      return -1;
    }
    // 对应原项目 fastBinarySearchBy 二分搜索
    final bIndex = _binarySearchByChapterPosition(charIndex);
    final index = (bIndex + 1).abs() - 1;
    // 判断是否已经排版到 charIndex ，没有则返回 -1
    if (!isCompleted && index == pageSize - 1) {
      final page = pages[index];
      final pageEndPos = page.chapterPosition + page.charSize;
      if (charIndex > pageEndPos) {
        return -1;
      }
    }
    return index;
  }

  /// 二分搜索 chapterPosition（对应原项目 CollectionExtensions.fastBinarySearchBy）
  ///
  /// 返回值与 Kotlin binarySearch 一致：
  /// - 找到则返回索引
  /// - 未找到则返回 -(insertionPoint + 1)
  int _binarySearchByChapterPosition(int charIndex) {
    var low = 0;
    var high = pages.length - 1;
    while (low <= high) {
      final mid = (low + high) >>> 1;
      final midVal = pages[mid].chapterPosition;
      if (midVal < charIndex) {
        low = mid + 1;
      } else if (midVal > charIndex) {
        high = mid - 1;
      } else {
        return mid;
      }
    }
    return -(low + 1);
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
  )..isCompleted = true;
}
