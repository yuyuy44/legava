import 'dart:async';
import '../entities/text_chapter.dart';
import '../entities/text_page.dart';
import '../entities/text_line.dart';
import '../entities/column/text_column.dart';
import 'layout_progress_listener.dart';

/// FontMetrics - 对应 Android 的 android.graphics.Paint.FontMetrics
///
/// 用于存储字体度量信息
class FontMetrics {
  final double ascent;
  final double descent;
  final double top;
  final double bottom;
  final double leading;

  FontMetrics({
    this.ascent = 0.0,
    this.descent = 0.0,
    this.top = 0.0,
    this.bottom = 0.0,
    this.leading = 0.0,
  });
}

/// 文本章节布局器 - 对应原 Android 项目的 TextChapterLayout.kt
class TextChapterLayout {
  final TextChapter textChapter;
  final List<TextPage> textPages;

  // 布局配置
  final double paddingLeft;
  final double paddingTop;
  final double visibleWidth;
  final double visibleHeight;
  final double viewWidth;
  final bool doublePage;

  // 样式配置
  final String paragraphIndent;
  final int titleMode;
  final bool useZhLayout;
  final bool isMiddleTitle;
  final bool textFullJustify;
  final int pageAnim;

  // 内部状态
  late TextPage pendingTextPage;
  double durY = 0.0;
  int absStartX = 0;
  final StringBuffer stringBuilder = StringBuffer();

  bool isCompleted = false;
  Exception? exception;

  final StreamController<TextPage> _channel =
      StreamController<TextPage>.broadcast();
  Stream<TextPage> get channel => _channel.stream;

  LayoutProgressListener? _listener;

  TextChapterLayout({
    required this.textChapter,
    required this.textPages,
    required this.paddingLeft,
    required this.paddingTop,
    required this.visibleWidth,
    required this.visibleHeight,
    required this.viewWidth,
    required this.doublePage,
    required this.paragraphIndent,
    required this.titleMode,
    required this.useZhLayout,
    required this.isMiddleTitle,
    required this.textFullJustify,
    required this.pageAnim,
  }) {
    pendingTextPage = TextPage();
    absStartX = paddingLeft.toInt();
  }

  /// 设置进度监听器（对应原项目 Line 122-135）
  void setProgressListener(LayoutProgressListener? listener) {
    try {
      if (isCompleted) {
        // 已完成，无操作
      } else if (exception != null) {
        listener?.onLayoutException(exception!);
      } else {
        _listener = listener;
      }
    } catch (e) {
      // 调用布局进度监听回调出错
    }
  }

  /// 取消布局（对应原项目 Line 137-140）
  void cancel() {
    _channel.close();
    _listener = null;
  }

  /// 页面完成回调（对应原项目 Line 142-162）
  void onPageCompleted() {
    final textPage = pendingTextPage;
    textPage.index = textPages.length;
    textPage.chapterIndex = textChapter.chapter?.index ?? 0;
    textPage.chapterSize = textChapter.chaptersSize;
    textPage.title = textChapter.title;
    textPage.doublePage = doublePage;
    textPage.paddingTop = paddingTop;
    textPage.isCompleted = true;
    textPage.textChapter = textChapter;
    textPage.upLinesPosition();
    textPage.upRenderHeight();

    textPages.add(textPage);
    _channel.add(textPage);

    try {
      _listener?.onLayoutPageCompleted(textPages.length - 1, textPage);
    } catch (e) {
      // 调用布局进度监听回调出错
    }
  }

  /// 布局完成回调（对应原项目 Line 164-174）
  void onCompleted() {
    _channel.close();
    try {
      _listener?.onLayoutComplete();
    } catch (e) {
      // 调用布局进度监听回调出错
    } finally {
      _listener = null;
    }
  }

  /// 异常回调（对应原项目 Line 176-190）
  void onException(Exception e) {
    _channel.close();
    exception = e;
    try {
      _listener?.onLayoutException(e);
    } catch (e) {
      // 调用布局进度监听回调出错
    } finally {
      _listener = null;
    }
  }

  /// 获取拆分完的章节数据（对应原项目 Line 195-324）
  Future<void> getTextChapter(
    String displayTitle,
    List<String> contents,
  ) async {
    try {
      // 处理标题
      if (titleMode != 2 ||
          textChapter.chapter?.isVolume == true ||
          contents.isEmpty) {
        final titles = displayTitle
            .split('\n')
            .where((t) => t.trim().isNotEmpty)
            .toList();
        for (final text in titles) {
          await setTypeText(
            text: text,
            isTitle: true,
            isFirstLine: true,
            emptyContent: contents.isEmpty,
            isVolumeTitle: textChapter.chapter?.isVolume ?? false,
          );
          if (pendingTextPage.lines.isNotEmpty) {
            pendingTextPage.lines.last.isParagraphEnd = true;
          }
          stringBuilder.write('\n');
        }
        durY += 10.0; // titleBottomSpacing
      }

      // 处理正文内容
      for (final content in contents) {
        await setTypeText(text: content, isTitle: false, isFirstLine: true);
        if (pendingTextPage.lines.isNotEmpty) {
          pendingTextPage.lines.last.isParagraphEnd = true;
        }
        stringBuilder.write('\n');
      }

      // 完成最后一页
      final textPage = pendingTextPage;
      final endPadding = 20.0;
      final durYPadding = durY + endPadding;
      if (textPage.height < durYPadding) {
        textPage.height = durYPadding;
      } else {
        textPage.height += endPadding;
      }
      textPage.text = stringBuilder.toString();

      onPageCompleted();
      onCompleted();
    } catch (e) {
      onException(e as Exception);
    }
  }

  /// 排版文字（对应原项目 Line 408-536）
  Future<void> setTypeText({
    required String text,
    required bool isTitle,
    required bool isFirstLine,
    bool emptyContent = false,
    bool isVolumeTitle = false,
  }) async {
    // TODO: 需要 ChapterProvider.titlePaint 和 contentPaint
    // TODO: 需要 TextMeasure 测量文本宽度

    final textHeight = isTitle ? 20.0 : 16.0; // 模拟字体高度
    final fontMetrics = FontMetrics(top: -18.0, bottom: 4.0);

    // 计算起始 Y 坐标
    durY = calculateStartY(isTitle, emptyContent, textHeight);

    // 使用 ZhLayout 或自然布局
    final layout = useZhLayout
        ? createZhLayout(text, visibleWidth, isFirstLine)
        : createNaturalLayout(text, visibleWidth);

    // 逐行处理
    for (int lineIndex = 0; lineIndex < layout.lineCount; lineIndex++) {
      final textLine = TextLine(isTitle: isTitle);
      await prepareNextPageIfNeed(durY + textHeight);

      final lineStart = layout.getLineStart(lineIndex);
      final lineEnd = layout.getLineEnd(lineIndex);
      final lineText = text.substring(lineStart, lineEnd);

      textLine.text = lineText;

      // 根据行类型选择不同的排版方式
      if (lineIndex == 0 && layout.lineCount > 1 && !isTitle && isFirstLine) {
        // 多行的第一行，非标题
        await addCharsToLineFirst(textLine, lineText, textHeight);
      } else if (lineIndex == layout.lineCount - 1) {
        // 最后一行或单行
        final startX = shouldCenterTitle(isTitle, emptyContent, isVolumeTitle)
            ? (visibleWidth - calculateLineWidth(lineText)) / 2
            : 0.0;
        await addCharsToLineNatural(textLine, lineText, startX);
      } else {
        // 中间行
        if (shouldCenterTitle(isTitle, emptyContent, isVolumeTitle)) {
          final startX = (visibleWidth - calculateLineWidth(lineText)) / 2;
          await addCharsToLineNatural(textLine, lineText, startX);
        } else {
          await addCharsToLineMiddle(textLine, lineText);
        }
      }

      // 双页模式标记
      if (doublePage) {
        textLine.isLeftLine = absStartX < viewWidth / 2;
      }

      // 计算位置信息
      calcTextLinePosition(textLine, stringBuilder.length);
      stringBuilder.write(lineText);

      // 更新行的上下边界
      textLine.upTopBottom(durY, textHeight, fontMetrics);

      // 添加到当前页
      pendingTextPage.addLine(textLine);
      durY += textHeight * 1.2; // lineSpacingExtra

      // 更新页面高度
      if (pendingTextPage.height < durY) {
        pendingTextPage.height = durY;
      }
    }

    durY += textHeight * 0.5; // paragraphSpacing
  }

  /// 计算起始 Y 坐标（对应原项目 Line 430-464）
  double calculateStartY(bool isTitle, bool emptyContent, double textHeight) {
    if (emptyContent && textPages.isEmpty) {
      // 内容为空时垂直居中
      final ty = (visibleHeight - textHeight) / 2;
      return ty > 20.0 ? ty : 20.0; // titleTopSpacing
    }

    if (isTitle && textPages.isEmpty && pendingTextPage.lines.isEmpty) {
      // 标题在首页且无内容时垂直居中
      final ty = (visibleHeight - textHeight) / 2;
      return ty > 20.0 ? ty : 20.0;
    }

    return durY;
  }

  /// 判断是否应该居中标题（对应原项目 Line 486-494, 503-506）
  bool shouldCenterTitle(bool isTitle, bool emptyContent, bool isVolumeTitle) {
    return isTitle && (isMiddleTitle || emptyContent || isVolumeTitle);
  }

  /// 计算行宽
  double calculateLineWidth(String text) {
    // TODO: 使用 TextMeasure 测量实际宽度
    return text.length * 16.0; // 简化计算
  }

  /// 创建 ZhLayout（对应原项目 Line 423-426）
  SimpleLayout createZhLayout(String text, double width, bool isFirstLine) {
    // TODO: 需要 TextMeasure.measureTextSplit
    final indentSize = isFirstLine ? paragraphIndent.length : 0;
    return SimpleLayout(text, width, indentSize);
  }

  /// 创建自然布局（对应原项目 Line 428）
  SimpleLayout createNaturalLayout(String text, double width) {
    return SimpleLayout(text, width, 0);
  }

  /// 有缩进，两端对齐（对应原项目 Line 561-602）
  Future<void> addCharsToLineFirst(
    TextLine textLine,
    String text,
    double textHeight,
  ) async {
    if (!textFullJustify) {
      await addCharsToLineNatural(textLine, text, 0.0);
      return;
    }

    // 添加缩进
    var x = 0.0;
    for (int i = 0; i < paragraphIndent.length; i++) {
      final x1 = x + 16.0; // indentCharWidth
      textLine.addColumn(
        TextColumn(
          charData: ' ',
          start: absStartX.toDouble() + x,
          end: absStartX.toDouble() + x1,
        ),
      );
      x = x1;
      textLine.indentWidth = x;
    }
    textLine.indentSize = paragraphIndent.length;

    // 添加剩余文本
    if (text.length > paragraphIndent.length) {
      final remainingText = text.substring(paragraphIndent.length);
      await addCharsToLineMiddle(textLine, remainingText);
    }
  }

  /// 无缩进，两端对齐（对应原项目 Line 607-666）
  Future<void> addCharsToLineMiddle(TextLine textLine, String text) async {
    if (!textFullJustify) {
      await addCharsToLineNatural(textLine, text, 0.0);
      return;
    }

    // TODO: 实现两端对齐逻辑
    await addCharsToLineNatural(textLine, text, 0.0);
  }

  /// 自然排列（对应原项目 Line 671-695）
  Future<void> addCharsToLineNatural(
    TextLine textLine,
    String text,
    double startX,
  ) async {
    var x = startX;
    textLine.startX = absStartX.toDouble() + startX;

    for (int i = 0; i < text.length; i++) {
      final char = text[i];
      final cw = 16.0; // 字符宽度
      final x1 = x + cw;

      await addCharToLine(textLine, char, x, x1, i + 1 == text.length);
      x = x1;
    }

    exceed(textLine, text);
  }

  /// 添加字符（对应原项目 Line 700-738）
  Future<void> addCharToLine(
    TextLine textLine,
    String char,
    double xStart,
    double xEnd,
    bool isLineEnd,
  ) async {
    // TODO: 处理图片占位符和评论标记
    final column = TextColumn(
      start: absStartX.toDouble() + xStart,
      end: absStartX.toDouble() + xEnd,
      charData: char,
    );
    textLine.addColumn(column);
  }

  /// 超出边界处理（对应原项目 Line 743-768）
  void exceed(TextLine textLine, String words) {
    if (words.length < 2) return;

    final visibleEnd = absStartX + visibleWidth.toInt();
    final columns = textLine.columns;

    if (columns.isEmpty) return;

    final endColumn = columns.last;
    final endX = endColumn.end.round();

    if (endX > visibleEnd) {
      textLine.exceed = true;
      // final cc = (endX - visibleEnd) / words.length;

      for (int i = 0; i < words.length; i++) {
        // TODO: 反向调整列位置
        // final py = cc * (words.length - i);
      }
    }
  }

  /// 计算文本行位置（对应原项目 Line 538-556）
  void calcTextLinePosition(TextLine textLine, int sbLength) {
    // 查找上一个段落的最后一行
    TextLine? lastLine;
    if (pendingTextPage.lines.isNotEmpty) {
      lastLine = pendingTextPage.lines.lastWhere(
        (line) => line.paragraphNum > 0,
        orElse: () => TextLine(),
      );
    }

    final paragraphNum = lastLine == null
        ? 1
        : (lastLine.isParagraphEnd
              ? lastLine.paragraphNum + 1
              : lastLine.paragraphNum);

    textLine.paragraphNum = paragraphNum;

    // 计算章节位置和页面位置
    int chapterPosition = 0;
    if (textPages.isNotEmpty && textPages.last.lines.isNotEmpty) {
      final lastPageLastLine = textPages.last.lines.last;
      chapterPosition =
          lastPageLastLine.chapterPosition +
          lastPageLastLine.charSize +
          (lastPageLastLine.isParagraphEnd ? 1 : 0);
    }

    textLine.chapterPosition = chapterPosition + sbLength;
    textLine.pagePosition = sbLength;
  }

  /// 准备下一页（对应原项目 Line 770-796）
  Future<void> prepareNextPageIfNeed([double requestHeight = -1.0]) async {
    if (requestHeight > visibleHeight || requestHeight == -1.0) {
      final textPage = pendingTextPage;

      // 更新页面高度
      if (textPage.height < durY) {
        textPage.height = durY;
      }

      if (doublePage && absStartX < viewWidth / 2) {
        // 当前页面左列结束
        textPage.leftLineSize = textPage.lineSize;
        absStartX = (viewWidth / 2 + paddingLeft).toInt();
      } else {
        // 当前页面结束
        if (textPage.leftLineSize == 0) {
          textPage.leftLineSize = textPage.lineSize;
        }
        textPage.text = stringBuilder.toString();
        onPageCompleted();

        // 新建页面
        pendingTextPage = TextPage();
        stringBuilder.clear();
        absStartX = paddingLeft.toInt();
      }

      durY = 0.0;
    }
  }
}

/// 简化的布局类（用于替代 Android 的 StaticLayout/ZhLayout）
class SimpleLayout {
  final String text;
  final double width;
  final int indentSize;

  SimpleLayout(this.text, this.width, this.indentSize);

  int get lineCount {
    // TODO: 实际计算行数
    return (text.length / 20).ceil(); // 简化计算
  }

  int getLineStart(int lineIndex) {
    return lineIndex * 20; // 简化计算
  }

  int getLineEnd(int lineIndex) {
    final start = getLineStart(lineIndex);
    return (start + 20).clamp(0, text.length); // 简化计算
  }
}
