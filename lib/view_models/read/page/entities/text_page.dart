import 'package:material_ui/material_ui.dart'; // TextPainter, TextSpan, TextStyle, TextDirection, TextAlign
import 'package:legava/view_models/read/page/entities/text_line.dart';
import 'package:legava/view_models/read/page/entities/text_paragraph.dart';
import 'package:legava/view_models/read/page/entities/text_chapter.dart';
import 'package:legava/view_models/read/page/entities/column/text_column.dart';
import 'package:legava/utils/canvasrecorder/canvas_recorder.dart'; // CanvasRecorder
import 'package:legava/helpers/config/read_book_config.dart'; // ReadBookConfig
import 'package:legava/view_models/read/page/provider/chapter_provider.dart'; // ChapterProvider
import 'package:legava/utils/app_i18n.dart';

/// 文本页实体 - 对应原 Android 项目的 TextPage.kt
class TextPage {
  int index;
  String text;
  String title;
  final List<TextLine> textLines;
  int chapterSize;
  int chapterIndex;
  double height;
  int leftLineSize;
  int renderHeight;

  // 计算属性
  List<TextLine> get lines => textLines;
  int get lineSize => textLines.length;
  int get charSize => text.isEmpty ? 1 : text.length;
  int get chapterPosition =>
      textLines.isNotEmpty ? textLines.first.chapterPosition : 0;

  Set<TextColumn> searchResult = {};
  bool isMsgPage = false;
  late CanvasRecorder canvasRecorder; // 对应原项目 Line 55
  bool doublePage = false;
  double paddingTop = 0.0;
  bool isCompleted = false;
  bool hasReadAloudSpan = false;

  TextChapter textChapter = TextChapter.emptyTextChapter;
  int get pageSize => textChapter.pageSize;

  TextPage({
    this.index = 0,
    String? text,
    String? title,
    List<TextLine>? textLines,
    this.chapterSize = 0,
    this.chapterIndex = 0,
    this.height = 0.0,
    this.leftLineSize = 0,
    this.renderHeight = 0,
  }) : text = text ?? AppI18n.t('loading_data'),
       title = title ?? AppI18n.t('loading_data'),
       textLines = textLines ?? [] {
    // 初始化 CanvasRecorder（对应原项目 Line 55）
    canvasRecorder = CanvasRecorder();
  }

  /// 段落缓存（对应原项目 by lazy，只计算一次）
  List<TextParagraph>? _paragraphsCache;

  /// 段落列表（对应原项目 Line 65-81）
  ///
  /// 使用 by lazy 只计算一次，缓存结果
  List<TextParagraph> get paragraphs {
    return _paragraphsCache ??= _computeParagraphs();
  }

  /// 计算段落列表（对应原项目 paragraphsInternal Line 69-81）
  List<TextParagraph> _computeParagraphs() {
    final paragraphs = <TextParagraph>[];
    final filteredLines = textLines
        .where((line) => line.paragraphNum > 0)
        .toList();
    if (filteredLines.isEmpty) return paragraphs;

    final offset = filteredLines.first.paragraphNum - 1;
    for (final line in filteredLines) {
      final paragraphIndex = line.paragraphNum - offset - 1;
      while (paragraphs.length <= paragraphIndex) {
        paragraphs.add(TextParagraph(num: paragraphs.length + 1));
      }
      paragraphs[paragraphIndex].textLines.add(line);
    }
    return paragraphs;
  }

  /// 添加行（对应原项目 Line 83-86）
  void addLine(TextLine line) {
    line.textPage = this;
    textLines.add(line);
  }

  /// 获取指定索引的行（对应原项目 Line 88-92）
  TextLine getLine(int index) {
    if (index >= 0 && index < textLines.length) {
      return textLines[index];
    }
    return textLines.last;
  }

  /// 底部对齐更新行位置（对应原项目 TextPage.upLinesPosition Line 97-138）
  void upLinesPosition() {
    // 对应原项目 Line 98
    if (!ReadBookConfig().textBottomJustify) return;

    // 对应原项目 Line 99
    if (textLines.length <= 1) return;

    // 对应原项目 Line 100-102
    if (leftLineSize == 0) {
      leftLineSize =
          textLines.length; // lineSize 在 Flutter 项目中是 textLines.length
    }

    // 对应原项目 Line 103-119：处理左页（或单页）
    _adjustLinesPosition(0, leftLineSize);

    // 对应原项目 Line 120-137：处理右页（双页模式）
    if (leftLineSize == textLines.length) return;
    _adjustLinesPosition(leftLineSize + 1, textLines.length);
  }

  /// 调整行位置（辅助方法，对应原项目 Line 103-119 和 121-137）
  void _adjustLinesPosition(int startIndex, int endIndex) {
    if (startIndex >= endIndex) return;

    final lastLine = textLines[endIndex - 1];

    // 对应原项目 Line 105/123：如果是图片行，跳过
    if (lastLine.isImage) return;

    // 对应原项目 Line 106/124：计算最后一行的高度
    final lastLineHeight = lastLine.lineBottom - lastLine.lineTop;

    // 对应原项目 Line 107/125：计算页面高度
    final pageHeight =
        lastLine.lineBottom +
        ChapterProvider.contentPaintTextHeight *
            ChapterProvider.lineSpacingExtra;

    // 对应原项目 Line 108/126：如果可见高度足够，不需要调整
    if (ChapterProvider.visibleHeight - pageHeight >= lastLineHeight) return;

    // 对应原项目 Line 109/127：计算剩余空间
    //
    // **必须扣掉下划线预留**：本函数是「底部对齐」，会把剩余空间全部分给行
    // 间距，最后一行正好顶到 visibleBottom。若不扣，排版阶段为下划线预留的
    // 空间会被这里吃光，末行下划线必然被 clipRect 裁掉——单双页都如此，
    // 因为单页也走 _adjustLinesPosition(0, leftLineSize)。
    final surplus =
        ChapterProvider.visibleBottom.toDouble() -
        lastLine.lineBottom -
        ChapterProvider.underlineReserve;

    // 对应原项目 Line 110/128：预留之后没有剩余空间就不做调整
    if (surplus <= 0) return;

    // 对应原项目 Line 111：增加页面高度
    height += surplus;

    // 对应原项目 Line 112/129：计算每行的调整量
    final lineCount = endIndex - startIndex;
    if (lineCount <= 1) return; // 避免除以零

    final tj = surplus / (lineCount - 1);

    // 对应原项目 Line 113-118/130-136：调整每行的位置
    for (int i = startIndex; i < endIndex; i++) {
      final line = textLines[i];
      final surplusIndex = i - startIndex;
      line.lineTop += tj * surplusIndex;
      line.lineBase += tj * surplusIndex;
      line.lineBottom += tj * surplusIndex;
    }
  }

  /// 格式化页面（对应原项目 TextPage.format Line 144-188）
  TextPage format() {
    // 对应原项目 Line 145
    if (textLines.isEmpty) {
      isMsgPage = true;
    }

    // 对应原项目 Line 146-186：如果是消息页，居中显示
    if (isMsgPage && ChapterProvider.viewWidth > 0) {
      textLines.clear();

      final visibleWidth =
          ChapterProvider.visibleRight - ChapterProvider.paddingLeft;
      final paint = ChapterProvider.contentPaint;

      if (paint == null) return this;

      // 对应原项目: StaticLayout(text, paint, visibleWidth, ALIGN_NORMAL, 1f, 0f, false)
      // Flutter 使用 TextPainter 替代 StaticLayout
      final textStyle = paint.text?.style ?? const TextStyle(fontSize: 16.0);
      final textPainter = TextPainter(
        text: TextSpan(text: text, style: textStyle),
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center, // 居中对齐（对应原项目居中显示）
      );

      textPainter.layout(maxWidth: visibleWidth.toDouble());

      // 计算 Y 坐标（垂直居中，对应原项目 Line 155-156）
      var y = (ChapterProvider.visibleHeight - textPainter.height) / 2.0;
      if (y < 0) y = 0;

      // 逐行处理（对应原项目 for (lineIndex in 0 until layout.lineCount)）
      final lineMetricsList = textPainter.computeLineMetrics();
      // 对应原项目 paint.letterSpacing * paint.textSize，用于 API 35+ 字符宽度修正
      final letterSpacing =
          (textStyle.letterSpacing ?? 0.0) * (textStyle.fontSize ?? 16.0);
      int charOffset = 0; // 跟踪当前行在全文中的起始字符偏移

      for (int lineIndex = 0; lineIndex < lineMetricsList.length; lineIndex++) {
        final lineMetrics = lineMetricsList[lineIndex];
        final textLine = TextLine();

        // 对应原项目 Line 159-163：设置行的位置
        textLine.lineTop =
            ChapterProvider.paddingTop.toDouble() +
            y +
            lineMetrics.baseline -
            lineMetrics.ascent;
        textLine.lineBase =
            ChapterProvider.paddingTop.toDouble() + y + lineMetrics.baseline;
        textLine.lineBottom =
            ChapterProvider.paddingTop.toDouble() +
            y +
            lineMetrics.baseline +
            lineMetrics.descent;

        // 对应原项目 Line 164-165：计算 X 坐标（水平居中）
        var x =
            ChapterProvider.paddingLeft.toDouble() +
            (visibleWidth - lineMetrics.width) / 2.0;

        // 对应原项目 Line 166-167: text.substring(layout.getLineStart(lineIndex), layout.getLineEnd(lineIndex))
        // 使用 TextPainter.getLineBoundary 获取精确的行起止字符偏移（替代估算每行字符数）
        final boundary = textPainter.getLineBoundary(
          TextPosition(offset: charOffset),
        );
        final lineStart = boundary.start;
        final lineEnd = boundary.end;
        textLine.text = text.substring(lineStart, lineEnd);
        charOffset = lineEnd; // 更新字符偏移量到下一行起点

        // 对应原项目 Line 168-179：为每个字符创建列
        // 原项目使用 StaticLayout.getDesiredWidth(char, paint) 测量字符宽度
        // Flutter 使用 TextPainter 测量单字符宽度（含 letterSpacing 修正，对齐 API 35+ 行为）
        for (int i = 0; i < textLine.text.length; i++) {
          final char = textLine.text[i];

          final charPainter = TextPainter(
            text: TextSpan(text: char, style: textStyle),
            textDirection: TextDirection.ltr,
          );
          charPainter.layout();

          // 对应原项目 API 35+: cw += letterSpacing
          final cw = charPainter.width + letterSpacing;
          final x1 = x + cw;

          textLine.addColumn(TextColumn(start: x, end: x1, charData: char));

          x = x1;
        }

        addLine(textLine);
      }

      // 对应原项目 Line 182-185
      height = ChapterProvider.visibleHeight.toDouble();
      upRenderHeight();
      invalidate();
      isCompleted = true;
    }

    return this;
  }

  /// 移除朗读标志（对应原项目 Line 193-202）
  TextPage removePageAloudSpan() {
    if (!hasReadAloudSpan) {
      return this;
    }
    hasReadAloudSpan = false;
    for (final line in textLines) {
      // 必须走 setter `readAloud`，不能直接给字段 isReadAloud 赋值：
      // setter 里才会 invalidate() 该行的 CanvasRecorder 缓存。
      line.readAloud = false;
    }
    return this;
  }

  /// 更新朗读标志（对应原项目 Line 208-234）
  ///
  /// 注意：给行打标记必须走 [TextLine.readAloud] setter，不能直接给字段
  /// `isReadAloud` 赋值 —— setter 内才会 `textPage.hasReadAloudSpan = true`
  /// 并 invalidate() 该行的 CanvasRecorder 缓存。直接赋值会导致
  /// [removePageAloudSpan] 的 `if (!hasReadAloudSpan) return` 恒成立，
  /// 旧高亮永远清除不掉，且改动不会重绘。
  void upPageAloudSpan(int aloudSpanStart) {
    removePageAloudSpan();
    var lineStart = 0;
    for (int index = 0; index < textLines.length; index++) {
      final textLine = textLines[index];
      final lineLength =
          textLine.text.length + (textLine.isParagraphEnd ? 1 : 0);
      if (aloudSpanStart >= lineStart &&
          aloudSpanStart < lineStart + lineLength) {
        // 向前查找
        for (int i = index - 1; i >= 0; i--) {
          if (textLines[i].isParagraphEnd) {
            break;
          } else {
            textLines[i].readAloud = true;
          }
        }
        // 向后查找
        for (int i = index; i < textLines.length; i++) {
          if (textLines[i].isParagraphEnd) {
            textLines[i].readAloud = true;
            break;
          } else {
            textLines[i].readAloud = true;
          }
        }
        break;
      }
      lineStart += lineLength;
    }
  }

  /// 阅读进度（对应原项目 Line 239-253）
  String get readProgress {
    if (chapterSize == 0 || (pageSize == 0 && chapterIndex == 0)) {
      return '0.0%';
    } else if (pageSize == 0) {
      final progress = (chapterIndex + 1.0) / chapterSize;
      return '${(progress * 100).toStringAsFixed(1)}%';
    }

    var percent =
        chapterIndex * 1.0 / chapterSize +
        1.0 / chapterSize * (index + 1) / pageSize;
    percent = percent * 100;

    if (percent.toStringAsFixed(1) == '100.0' &&
        (chapterIndex + 1 != chapterSize || index + 1 != pageSize)) {
      return '99.9%';
    }
    return '${percent.toStringAsFixed(1)}%';
  }

  /// 根据行和列返回字符在本页的位置（对应原项目 Line 261-278）
  int getPosByLineColumn(int lineIndex, int columnIndex) {
    var length = 0;
    final maxIndex = lineIndex < textLines.length
        ? lineIndex
        : textLines.length - 1;

    for (int index = 0; index < maxIndex; index++) {
      length += textLines[index].charSize;
      if (textLines[index].isParagraphEnd) {
        length++;
      }
    }

    final columns = textLines[maxIndex].columns;
    for (
      int index = 0;
      index < columnIndex && index < columns.length;
      index++
    ) {
      final column = columns[index];
      if (column is TextColumn) {
        length += column.charData.length;
      }
    }
    return length;
  }

  /// 判断章节字符位置是否在这一页中（对应原项目 Line 293-298）
  bool containPos(int chapterPos) {
    if (textLines.isEmpty) return false;
    final line = textLines.first;
    final startPos = line.chapterPosition;
    final endPos = startPos + charSize;
    return chapterPos >= startPos && chapterPos < endPos;
  }

  /// 使页面失效（对应原项目 TextPage.invalidate Line 344-346）
  void invalidate() {
    // 对应原项目 Line 345
    canvasRecorder.invalidate();
  }

  /// 使所有行失效（对应原项目 Line 348-353）
  void invalidateAll() {
    for (final line in textLines) {
      line.invalidateSelf();
    }
    invalidate();
  }

  /// 是否有图片或为空（对应原项目 Line 362-364）
  bool hasImageOrEmpty() {
    return textLines.any((line) => line.isImage) || textLines.isEmpty;
  }

  /// 回收记录器（对应原项目 TextPage.recycleRecorders Line 355-360）
  void recycleRecorders() {
    // 回收 CanvasRecorder（对应原项目 Line 356）
    canvasRecorder.recycle();

    // 回收所有 TextLine 的记录器（对应原项目 Line 357-359）
    for (final line in textLines) {
      line.recycleRecorder();
    }
  }

  /// 绘制页面（对应原项目 TextPage.draw Line 300-311）
  void draw(dynamic view, Canvas canvas, double relativeOffset) {
    // 架构差异：原项目 optimizeRender=true 时使用 CanvasRecorder 缓存绘制命令避免每帧重绘。
    // Flutter 通过 CustomPaint + RepaintBoundary 实现等效缓存，无需 CanvasRecorder 预渲染路径。
    // 因此直接调用 drawPage，与原项目 optimizeRender=false 路径一致。
    canvas.save();
    canvas.translate(0, relativeOffset);
    drawPage(view, canvas);
    canvas.restore();
  }

  /// 绘制页面内容（对应原项目 TextPage.drawPage Line 328-335）
  void drawPage(dynamic view, Canvas canvas) {
    // 遍历所有行，调用行的 draw 方法（对应原项目 Line 329-334）
    for (final line in lines) {
      canvas.save();
      canvas.translate(0, line.lineTop);
      line.draw(view, canvas);
      canvas.restore();
    }
  }

  /// 更新渲染高度（对应原项目 Line 366-372）
  void upRenderHeight() {
    if (textLines.isEmpty) return;
    renderHeight = textLines.last.lineBottom.ceil().toInt();
    if (leftLineSize > 0 && leftLineSize != textLines.length) {
      final leftHeight = textLines[leftLineSize - 1].lineBottom.ceil().toInt();
      renderHeight = renderHeight > leftHeight ? renderHeight : leftHeight;
    }
  }

  static final TextPage emptyTextPage = TextPage();
}
