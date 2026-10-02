import 'package:flutter/material.dart'; // Canvas
import 'package:legava/view_models/read/page/entities/column/base_column.dart';
import 'package:legava/view_models/read/page/entities/column/text_column.dart';
import 'package:legava/view_models/read/page/entities/text_page.dart';
import 'package:legava/utils/canvasrecorder/canvas_recorder.dart'; // CanvasRecorder
import 'package:legava/view_models/read/page/provider/chapter_provider.dart'; // ChapterProvider
import 'package:legava/view_models/read/page/provider/text_chapter_layout.dart'; // FontMetrics
import 'package:legava/helpers/config/app_config.dart'; // AppConfig
import 'package:legava/helpers/config/read_book_config.dart'; // ReadBookConfig
import 'package:legava/helpers/config/theme_config.dart'; // ThemeConfig
import 'package:legava/helpers/paint_pool.dart'; // PaintPool
import 'package:legava/view_models/read_book.dart'; // ReadBookNotifier (对应原项目 ReadBook)

/// 文本行实体 - 对应原 Android 项目的 TextLine.kt
class TextLine {
  String text;
  final List<BaseColumn> textColumns;
  double lineTop;
  double lineBase;
  double lineBottom;
  double indentWidth;
  int paragraphNum;
  int chapterPosition;
  int pagePosition;
  bool isTitle;
  bool isParagraphEnd;
  bool isImage;
  double startX;
  int indentSize;
  double extraLetterSpacing;
  double extraLetterSpacingOffsetX;
  double wordSpacing;
  bool exceed;
  bool onlyTextColumn;

  // 计算属性
  List<BaseColumn> get columns => textColumns;
  int get charSize => text.length;
  double get lineStart =>
      textColumns.isNotEmpty ? textColumns.first.start : 0.0;
  double get lineEnd => textColumns.isNotEmpty ? textColumns.last.end : 0.0;
  Iterable<int> get chapterIndices sync* {
    for (int i = chapterPosition; i <= chapterPosition + charSize; i++) {
      yield i;
    }
  }

  double get height => lineBottom - lineTop;

  bool isReadAloud = false;
  TextPage textPage = TextPage.emptyTextPage;
  bool isLeftLine = true;
  late CanvasRecorder canvasRecorder; // 对应原项目 Line 56
  int searchResultColumnCount = 0;

  TextLine({
    this.text = '',
    List<BaseColumn>? textColumns,
    this.lineTop = 0.0,
    this.lineBase = 0.0,
    this.lineBottom = 0.0,
    this.indentWidth = 0.0,
    this.paragraphNum = 0,
    this.chapterPosition = 0,
    this.pagePosition = 0,
    this.isTitle = false,
    this.isParagraphEnd = false,
    this.isImage = false,
    this.startX = 0.0,
    this.indentSize = 0,
    this.extraLetterSpacing = 0.0,
    this.extraLetterSpacingOffsetX = 0.0,
    this.wordSpacing = 0.0,
    this.exceed = false,
    this.onlyTextColumn = true,
  }) : textColumns = textColumns ?? [] {
    // 初始化 CanvasRecorder（对应原项目 Line 56）
    canvasRecorder = CanvasRecorder();
  }

  /// 添加列（对应原项目 Line 71-77）
  void addColumn(BaseColumn column) {
    if (column.runtimeType.toString() != 'TextColumn') {
      onlyTextColumn = false;
    }
    column.textLine = this;
    textColumns.add(column);
  }

  /// 获取指定索引的列（对应原项目 Line 79-83）
  BaseColumn getColumn(int index) {
    if (index >= 0 && index < textColumns.length) {
      return textColumns[index];
    }
    return textColumns.last;
  }

  /// 反向获取列（对应原项目 Line 85-87）
  BaseColumn getColumnReverseAt(int index, {int offset = 0}) {
    return textColumns[textColumns.length - 1 - offset - index];
  }

  /// 获取列数量（对应原项目 Line 89-91）
  int getColumnsCount() => textColumns.length;

  /// 更新顶部和底部位置（对应原项目 TextLine.upTopBottom Line 93-97）
  void upTopBottom(double durY, double textHeight, dynamic fontMetrics) {
    // 对应原项目 Line 94-96
    lineTop = ChapterProvider.paddingTop.toDouble() + durY;
    lineBottom = lineTop + textHeight;

    // 对应原项目 Line 96: lineBase = lineBottom - fontMetrics.descent
    // fontMetrics 是 FontMetrics 对象（来自 text_chapter_layout.dart）
    if (fontMetrics is FontMetrics) {
      lineBase = lineBottom - fontMetrics.descent;
    } else {
      lineBase = lineBottom;
    }
  }

  /// 判断触摸点是否在此行内（对应原项目 Line 99-104）
  bool isTouch(double x, double y, double relativeOffset) {
    return y > lineTop + relativeOffset &&
        y < lineBottom + relativeOffset &&
        x >= lineStart &&
        x <= lineEnd;
  }

  /// 判断 Y 坐标是否在此行内（对应原项目 Line 106-109）
  bool isTouchY(double y, double relativeOffset) {
    return y > lineTop + relativeOffset && y < lineBottom + relativeOffset;
  }

  /// 判断是否可见（对应原项目 TextLine.isVisible Line 111-143）
  bool isVisible(double relativeOffset) {
    // 对应原项目 Line 112-142
    final top = lineTop + relativeOffset;
    final bottom = lineBottom + relativeOffset;
    final width = bottom - top;
    final visibleTop = ChapterProvider.paddingTop.toDouble();
    final visibleBottom = ChapterProvider.visibleBottom.toDouble();

    bool visible;

    if (top >= visibleTop && bottom <= visibleBottom) {
      // 完全可视（对应原项目 Line 119）
      visible = true;
    } else if (top <= visibleTop && bottom >= visibleBottom) {
      // 完全覆盖可视区域（对应原项目 Line 120）
      visible = true;
    } else if (top < visibleTop &&
        bottom > visibleTop &&
        bottom < visibleBottom) {
      // 上方第一行部分可视（对应原项目 Line 122-129）
      if (isImage) {
        visible = true;
      } else {
        final visibleRate = (bottom - visibleTop) / width;
        visible = visibleRate > 0.6;
      }
    } else if (top > visibleTop &&
        top < visibleBottom &&
        bottom > visibleBottom) {
      // 下方第一行部分可视（对应原项目 Line 131-138）
      if (isImage) {
        visible = true;
      } else {
        final visibleRate = (visibleBottom - top) / width;
        visible = visibleRate > 0.6;
      }
    } else {
      // 不可视（对应原项目 Line 140）
      visible = false;
    }

    return visible;
  }

  /// 设置朗读状态（对应原项目 Line 58-67）
  set readAloud(bool value) {
    if (isReadAloud != value) {
      invalidate();
    }
    if (value) {
      textPage.hasReadAloudSpan = true;
    }
    isReadAloud = value;
  }

  /// 绘制行（对应原项目 TextLine.draw Line 145-153）
  void draw(dynamic view, dynamic canvas) {
    if (canvas is! Canvas) return;

    // 对应原项目 Line 146-152: 根据 AppConfig.optimizeRender 决定是否使用 CanvasRecorder 缓存
    if (AppConfig.instance.optimizeRender) {
      // 原项目使用 view.width，Flutter 中使用 ChapterProvider.viewWidth（对应 ContentTextView 宽度）
      canvasRecorder.recordIfNeededThenDraw(
        canvas,
        ChapterProvider.viewWidth,
        height.toInt(),
        (recordCanvas) => drawTextLine(view, recordCanvas),
      );
    } else {
      drawTextLine(view, canvas);
    }
  }

  /// 绘制文本行（对应原项目 TextLine.drawTextLine Line 155-177）
  void drawTextLine(dynamic view, Canvas canvas) {
    // 对应原项目 Line 156-162: 满足条件时使用快速绘制
    if (checkFastDraw()) {
      fastDrawTextLine(view, canvas);
    } else {
      // 遍历所有列，调用列的 draw 方法（对应原项目 Line 159-161）
      for (final column in columns) {
        column.draw(view, canvas);
      }
    }

    // 墨水屏模式下的朗读和搜索下划线（对应原项目 Line 164-172）
    if (AppConfig.instance.isEInkMode &&
        (isReadAloud || searchResultColumnCount > 0)) {
      // 使用 PaintPool.underlinePaint 复用 Paint 对象
      final lineY = height - 1.0;
      canvas.drawLine(
        Offset(lineStart + indentWidth, lineY),
        Offset(lineEnd, lineY),
        PaintPool.underlinePaint,
      );
    }

    // 下划线模式（对应原项目 Line 174-176）
    // 原项目: if (ReadBookConfig.underline && !isImage && ReadBook.book?.isImage != true)
    if (ReadBookConfig.instance.underline &&
        !isImage &&
        ReadBookNotifier.instance?.book?.isImage != true) {
      drawUnderline(canvas);
    }
  }

  /// 快速绘制整行文本（对应原项目 TextLine.fastDrawTextLine Line 179-213）
  ///
  /// 当满足条件（无选中、无搜索结果、无图片）时，使用 TextPainter 一次性绘制整行文本，
  /// 而非逐列绘制，提升渲染性能。
  void fastDrawTextLine(dynamic view, Canvas canvas) {
    // 获取文字颜色（对应原项目 Line 186-190）
    final int textColor;
    if (isReadAloud) {
      // 对应原项目 ThemeStore.accentColor
      textColor = ThemeConfig.getAccentColor();
    } else {
      // 对应原项目 ReadBookConfig.textColor
      textColor = ReadBookConfig.instance.textColor;
    }

    // 获取字体度量（对应原项目 Line 181-185）
    final fontMetrics = isTitle
        ? ChapterProvider.titlePaintFontMetrics
        : ChapterProvider.contentPaintFontMetrics;

    // 计算 Y 坐标（与 TextColumn.draw 一致）
    final y = (lineBase - lineTop) + (fontMetrics?.ascent ?? 0);

    // 计算 X 偏移（对应原项目 Line 196-205）
    // 原项目: val offsetX = if (atLeastApi35) letterSpacingHalf else extraLetterSpacingOffsetX
    // Flutter 无 API 级别概念，使用 extraLetterSpacingOffsetX
    final offsetX = extraLetterSpacingOffsetX;

    // 绘制整行文本（对应原项目 Line 205: canvas.drawText(text, indentSize, text.length, startX + offsetX, lineBase - lineTop, paint)）
    final drawText = indentSize < text.length ? text.substring(indentSize) : '';
    if (drawText.isNotEmpty) {
      final letterSpacing = ReadBookConfig.shareConfig?.letterSpacing ?? 0.1;
      final fontSize = isTitle
          ? ChapterProvider.titlePaint?.text?.style?.fontSize ?? 16.0
          : ChapterProvider.contentPaint?.text?.style?.fontSize ?? 16.0;
      final textBold = ReadBookConfig.instance.config.textBold;
      final fontWeight = isTitle
          ? (textBold == 1
                ? FontWeight.w900
                : textBold == 2
                ? FontWeight.normal
                : FontWeight.bold)
          : (textBold == 1
                ? FontWeight.bold
                : textBold == 2
                ? FontWeight.w300
                : FontWeight.normal);

      final span = TextSpan(
        text: drawText,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: fontWeight,
          color: Color(textColor),
          letterSpacing: letterSpacing + extraLetterSpacing,
          // 对应原项目 TextLine.fastDrawTextLine Line 201-202
          // 当 wordSpacing != 0 时应用到 paint，使整行文本的字间距与列位置匹配
          wordSpacing: wordSpacing != 0.0 ? wordSpacing : null,
        ),
      );

      final painter = TextPainter(
        text: span,
        textDirection: TextDirection.ltr,
      );
      painter.layout();
      painter.paint(canvas, Offset(startX + offsetX, y));
    }

    // 绘制选中列的背景矩形（对应原项目 Line 207-212）
    // 使用 PaintPool.selectedPaint 复用 Paint 对象，避免每行选中字符创建新 Paint
    for (final column in columns) {
      if (column is TextColumn && column.selected) {
        canvas.drawRect(
          Rect.fromLTWH(column.start, 0.0, column.end - column.start, height),
          PaintPool.selectedPaint,
        );
      }
    }
  }

  /// 判断是否可以使用快速绘制（对应原项目 TextLine.checkFastDraw Line 229-237）
  bool checkFastDraw() {
    if (!AppConfig.instance.optimizeRender ||
        exceed ||
        !onlyTextColumn ||
        textPage.isMsgPage) {
      return false;
    }
    // Flutter 中 wordSpacing 始终可用，无需原项目的 atLeastApi26/wordSpacingWorking 检查
    return searchResultColumnCount == 0;
  }

  /// 绘制下划线（对应原项目 TextLine.drawUnderline Line 218-227）
  void drawUnderline(Canvas canvas) {
    // 使用 PaintPool.underlinePaint 复用 Paint 对象
    final lineY = height - 1.0;
    canvas.drawLine(
      Offset(lineStart + indentWidth, lineY),
      Offset(lineEnd, lineY),
      PaintPool.underlinePaint,
    );
  }

  /// 使此行失效（对应原项目 Line 239-242）
  void invalidate() {
    invalidateSelf();
    textPage.invalidate();
  }

  /// 使自身失效（对应原项目 Line 244-246）
  void invalidateSelf() {
    // CanvasRecorder 缓存失效（对应原项目 Line 245）
    canvasRecorder.invalidate();
  }

  /// 回收记录器（对应原项目 TextLine.recycleRecorder Line 248-250）
  void recycleRecorder() {
    // 回收 CanvasRecorder（对应原项目 Line 249）
    canvasRecorder.recycle();
  }

  /// 复制文本行（对应原项目 TextLine.copy Line 252-273）
  TextLine copy() {
    return TextLine(
      text: text,
      textColumns: List<BaseColumn>.from(textColumns),
      lineTop: lineTop,
      lineBase: lineBase,
      lineBottom: lineBottom,
      indentWidth: indentWidth,
      paragraphNum: paragraphNum,
      chapterPosition: chapterPosition,
      pagePosition: pagePosition,
      isTitle: isTitle,
      isParagraphEnd: isParagraphEnd,
      isImage: isImage,
      startX: startX,
      indentSize: indentSize,
      extraLetterSpacing: extraLetterSpacing,
      extraLetterSpacingOffsetX: extraLetterSpacingOffsetX,
      wordSpacing: wordSpacing,
      exceed: exceed,
      onlyTextColumn: onlyTextColumn,
    );
  }

  static final TextLine emptyTextLine = TextLine();
}
