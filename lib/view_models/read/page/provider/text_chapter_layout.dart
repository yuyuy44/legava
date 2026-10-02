import 'dart:async';
import 'package:flutter/painting.dart'; // TextPainter, TextSpan, TextDirection, TextPosition
import 'package:legava/view_models/read/page/entities/text_chapter.dart';
import 'package:legava/view_models/read/page/entities/text_page.dart';
import 'package:legava/view_models/read/page/entities/text_line.dart';
import 'package:legava/view_models/read/page/entities/column/text_column.dart';
import 'package:legava/view_models/read/page/entities/column/base_column.dart'; // BaseColumn
import 'package:legava/view_models/read/page/entities/column/image_column.dart'; // ImageColumn
import 'package:legava/view_models/read/page/provider/layout_progress_listener.dart';
import 'package:legava/view_models/read/page/provider/chapter_provider.dart'; // ChapterProvider
import 'package:legava/view_models/read/page/provider/zh_layout.dart'; // ZhLayout
import 'package:legava/data/entities/book.dart'; // Book
import 'package:legava/models/image_provider.dart'; // ImageProviderManager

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
  final Book book; // 对应原项目 Line 44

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
    required this.book, // 对应原项目 Line 44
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
    unawaited(_channel.close());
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
    unawaited(_channel.close());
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
    unawaited(_channel.close());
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
      const endPadding = 20.0;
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
    // 使用 ChapterProvider.titlePaint 和 contentPaint
    // 使用 TextMeasure 测量文本宽度（通过 calculateLineWidth 方法）

    final textHeight = isTitle
        ? ChapterProvider.titlePaintTextHeight
        : ChapterProvider.contentPaintTextHeight;
    final fontMetrics = isTitle
        ? ChapterProvider.titlePaintFontMetrics
        : ChapterProvider.contentPaintFontMetrics;
    final lineSpacingExtra = ChapterProvider.lineSpacingExtra;
    final paragraphSpacing = ChapterProvider.paragraphSpacing;

    // 计算起始 Y 坐标
    durY = calculateStartY(isTitle, emptyContent, textHeight);

    // 使用 ZhLayout 或自然布局
    final layout = useZhLayout
        ? createZhLayout(text, visibleWidth, isFirstLine, isTitle: isTitle)
        : createNaturalLayout(text, visibleWidth, isTitle: isTitle);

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
        await addCharsToLineFirst(textLine, lineText, textHeight, isTitle: isTitle);
      } else if (lineIndex == layout.lineCount - 1) {
        // 最后一行或单行
        final startX = shouldCenterTitle(isTitle, emptyContent, isVolumeTitle)
            ? (visibleWidth - calculateLineWidth(lineText, isTitle: isTitle)) / 2
            : 0.0;
        await addCharsToLineNatural(textLine, lineText, startX, isTitle: isTitle);
      } else {
        // 中间行
        if (shouldCenterTitle(isTitle, emptyContent, isVolumeTitle)) {
          final startX = (visibleWidth - calculateLineWidth(lineText, isTitle: isTitle)) / 2;
          await addCharsToLineNatural(textLine, lineText, startX, isTitle: isTitle);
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
      durY += textHeight * lineSpacingExtra;

      // 更新页面高度
      if (pendingTextPage.height < durY) {
        pendingTextPage.height = durY;
      }
    }

    durY += textHeight * paragraphSpacing / 10.0;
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

  /// 计算行宽（对应原项目 Line 421-422）
  double calculateLineWidth(String text, {bool isTitle = false}) {
    final measure = isTitle
        ? ChapterProvider.titleTextMeasure
        : ChapterProvider.textMeasure;
    if (measure == null) {
      return text.length * 16.0;
    }
    return measure.measureText(text);
  }

  /// 创建 ZhLayout（对应原项目 Line 423-426）
  SimpleLayout createZhLayout(String text, double width, bool isFirstLine, {bool isTitle = false}) {
    final measure = isTitle
        ? ChapterProvider.titleTextMeasure
        : ChapterProvider.textMeasure;
    if (measure == null) {
      final indentSize = isFirstLine ? paragraphIndent.length : 0;
      return SimpleLayout(text, width, indentSize);
    }

    final result = measure.measureTextSplit(text);
    final words = result.first;
    final widths = result.second;

    final indentSize = isFirstLine ? paragraphIndent.length : 0;

    final cnCharWidth = measure.chineseCharWidth;

    final breakResults = ZhLayout.layout(
      text,
      words,
      widths,
      width,
      indentSize,
      cnCharWidth,
    );

    return ZhLayoutWrapper(
      text: text,
      width: width,
      indentSize: indentSize,
      breakResults: breakResults,
    );
  }

  /// 创建自然布局（对应原项目 Line 428）
  SimpleLayout createNaturalLayout(String text, double width, {bool isTitle = false}) {
    return SimpleLayout(text, width, 0, isTitle: isTitle);
  }

  /// 有缩进，两端对齐（对应原项目 Line 561-602）
  Future<void> addCharsToLineFirst(
    TextLine textLine,
    String text,
    double textHeight, {
    bool isTitle = false,
  }) async {
    if (!textFullJustify) {
      await addCharsToLineNatural(textLine, text, 0.0, isTitle: isTitle);
      return;
    }

    final measure = isTitle
        ? ChapterProvider.titleTextMeasure
        : ChapterProvider.textMeasure;
    final indentCharWidth = measure?.chineseCharWidth ?? 16.0;

    var x = 0.0;
    for (int i = 0; i < paragraphIndent.length; i++) {
      final x1 = x + indentCharWidth;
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

    if (text.length > paragraphIndent.length) {
      final remainingText = text.substring(paragraphIndent.length);
      await addCharsToLineMiddle(textLine, remainingText, isTitle: isTitle);
    }
  }

  /// 无缩进，两端对齐（对应原项目 Line 607-666）
  Future<void> addCharsToLineMiddle(TextLine textLine, String text, {bool isTitle = false}) async {
    if (!textFullJustify) {
      await addCharsToLineNatural(textLine, text, 0.0, isTitle: isTitle);
      return;
    }

    final measure = isTitle
        ? ChapterProvider.titleTextMeasure
        : ChapterProvider.textMeasure;
    if (measure == null) {
      await addCharsToLineNatural(textLine, text, 0.0, isTitle: isTitle);
      return;
    }

    final desiredWidth = measure.measureText(text);
    final residualWidth = visibleWidth - desiredWidth;

    final spaceSize = text.split(' ').length - 1;

    textLine.startX = absStartX.toDouble();

    if (spaceSize > 1) {
      final d = residualWidth / spaceSize;
      textLine.wordSpacing = d;

      var x = 0.0;
      for (int i = 0; i < text.length; i++) {
        final char = text[i];
        final cw = measure.measureText(char);
        final x1 = char == ' '
            ? (i != text.length - 1 ? (x + cw + d) : (x + cw))
            : (x + cw);

        await addCharToLine(textLine, char, x, x1, i + 1 == text.length);
        x = x1;
      }
    } else {
      final gapCount = text.length - 1;
      final d = gapCount > 0 ? residualWidth / gapCount : 0.0;
      final textHeight = isTitle
          ? ChapterProvider.titlePaintTextHeight
          : ChapterProvider.contentPaintTextHeight;
      textLine.extraLetterSpacingOffsetX = -d / 2;
      textLine.extraLetterSpacing = d / textHeight;

      var x = 0.0;
      for (int i = 0; i < text.length; i++) {
        final char = text[i];
        final cw = measure.measureText(char);
        final x1 = i != text.length - 1 ? (x + cw + d) : (x + cw);

        await addCharToLine(textLine, char, x, x1, i + 1 == text.length);
        x = x1;
      }
    }

    exceed(textLine, text);
  }

  /// 自然排列（对应原项目 Line 671-695）
  Future<void> addCharsToLineNatural(
    TextLine textLine,
    String text,
    double startX, {
    bool isTitle = false,
  }) async {
    var x = startX;
    textLine.startX = absStartX.toDouble() + startX;

    final measure = isTitle
        ? ChapterProvider.titleTextMeasure
        : ChapterProvider.textMeasure;

    for (int i = 0; i < text.length; i++) {
      final char = text[i];
      final cw = measure?.measureText(char) ?? 16.0;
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
    bool isLineEnd, [
    List<String>? srcList,
  ]) async {
    BaseColumn column;

    // 处理图片占位符（对应原项目 Line 711-718）
    if (srcList != null &&
        srcList.isNotEmpty &&
        char == ChapterProvider.srcReplaceChar) {
      final src = srcList.removeAt(0);
      // 调用 ImageProviderManager.cacheImage 缓存图片（对应原项目 Line 713）
      await ImageProviderManager.cacheImage(book, src, null);
      column = ImageColumn(
        start: absStartX.toDouble() + xStart,
        end: absStartX.toDouble() + xEnd,
        imageUrl: src,
      );
    }
    // 处理评论标记（对应原项目 Line 721-727，已注释）
    // else if (isLineEnd && char == ChapterProvider.reviewChar) {
    //   column = ReviewColumn(
    //     start: absStartX.toDouble() + xStart,
    //     end: absStartX.toDouble() + xEnd,
    //     count: 100, // 从实际数据获取评论数量
    //   );
    // }
    else {
      // 普通文本
      column = TextColumn(
        start: absStartX.toDouble() + xStart,
        end: absStartX.toDouble() + xEnd,
        charData: char,
      );
    }

    textLine.addColumn(column);
  }

  /// 超出边界处理（对应原项目 Line 743-768）
  void exceed(TextLine textLine, String words) {
    var size = words.length;
    if (size < 2) return;

    final visibleEnd = absStartX + visibleWidth.toInt();
    final columns = textLine.columns;

    if (columns.isEmpty) return;

    var offset = 0;
    // 如果最后一个字符是空格，则跳过它（对应原项目 Line 749-755）
    BaseColumn endColumn;
    if (words.endsWith(' ')) {
      size--;
      offset++;
      endColumn = columns[columns.length - 1 - offset];
    } else {
      endColumn = columns.last;
    }

    final endX = endColumn.end.round();
    if (endX > visibleEnd) {
      textLine.exceed = true;
      final cc = (endX - visibleEnd) / size;

      // 反向调整列位置（对应原项目 Line 760-766）
      for (int i = 0; i < size; i++) {
        final column = textLine.getColumnReverseAt(i, offset: offset);
        final py = cc * (size - i);
        column.start -= py;
        column.end -= py;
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
  final bool isTitle;

  int? _cachedLineCount;
  List<int>? _cachedLineStarts;
  List<int>? _cachedLineEnds;

  SimpleLayout(this.text, this.width, this.indentSize, {this.isTitle = false});

  /// 实际计算行数（对应原项目 StaticLayout.getLineCount）
  int get lineCount {
    if (_cachedLineCount != null) return _cachedLineCount!;

    final textStyle = isTitle
        ? (ChapterProvider.titlePaint?.text as TextSpan?)?.style
        : (ChapterProvider.contentPaint?.text as TextSpan?)?.style;
    final textPainter = TextPainter(
      text: TextSpan(text: text, style: textStyle),
      textDirection: TextDirection.ltr,
    );
    textPainter.layout(maxWidth: width);

    final lineMetrics = textPainter.computeLineMetrics();
    _cachedLineCount = lineMetrics.length;

    _cachedLineStarts = <int>[];
    _cachedLineEnds = <int>[];

    for (int i = 0; i < lineMetrics.length; i++) {
      final metric = lineMetrics[i];

      // 获取行起始位置的字符偏移
      final startPos = textPainter.getPositionForOffset(
        Offset(metric.left, metric.baseline - metric.ascent),
      );
      _cachedLineStarts!.add(startPos.offset);

      // 获取行结束位置的字符偏移
      final endPos = textPainter.getPositionForOffset(
        Offset(metric.left + metric.width, metric.baseline - metric.ascent),
      );
      _cachedLineEnds!.add(endPos.offset);
    }

    return _cachedLineCount!;
  }

  int getLineStart(int lineIndex) {
    if (_cachedLineStarts == null) {
      // 触发 lineCount 计算以初始化缓存
      lineCount;
    }
    if (lineIndex < 0 || lineIndex >= _cachedLineStarts!.length) return 0;
    return _cachedLineStarts![lineIndex];
  }

  int getLineEnd(int lineIndex) {
    if (_cachedLineEnds == null) {
      // 触发 lineCount 计算以初始化缓存
      lineCount;
    }
    if (lineIndex < 0 || lineIndex >= _cachedLineEnds!.length) {
      return text.length;
    }
    return _cachedLineEnds![lineIndex];
  }
}

/// ZhLayout 包装器 - 将 ZhLayout 的结果适配到 SimpleLayout 接口
class ZhLayoutWrapper extends SimpleLayout {
  final List<BreakResult> breakResults;

  ZhLayoutWrapper({
    required String text,
    required double width,
    required int indentSize,
    required this.breakResults,
  }) : super(text, width, indentSize);

  @override
  int get lineCount => breakResults.length;

  @override
  int getLineStart(int lineIndex) {
    if (lineIndex < 0 || lineIndex >= breakResults.length) return 0;
    return breakResults[lineIndex].lineStart;
  }

  @override
  int getLineEnd(int lineIndex) {
    if (lineIndex < 0 || lineIndex >= breakResults.length) return text.length;
    if (lineIndex == breakResults.length - 1) return text.length;
    return breakResults[lineIndex + 1].lineStart;
  }
}
