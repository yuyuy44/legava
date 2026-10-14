import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart'; // Canvas
import 'package:legava/view_models/read/page/entities/column/base_column.dart';
import 'package:legava/view_models/read/page/entities/column/text_column.dart';
import 'package:legava/view_models/read/page/entities/text_page.dart';
import 'package:legava/utils/canvasrecorder/canvas_recorder.dart'; // CanvasRecorder
import 'package:legava/view_models/read/page/provider/chapter_provider.dart'; // ChapterProvider
import 'package:legava/view_models/read/page/entities/font_metrics.dart'; // FontMetrics
import 'package:legava/helpers/config/app_config.dart'; // AppConfig
import 'package:legava/helpers/config/read_book_config.dart'; // ReadBookConfig
import 'package:legava/helpers/config/theme_config.dart'; // ThemeConfig
import 'package:legava/helpers/paint_pool.dart'; // PaintPool
import 'package:legava/view_models/read_book.dart'; // ReadBookNotifier (对应原项目 ReadBook)
import 'package:legava/helpers/highlight/highlight_geometry.dart'; // HighlightGeometry
import 'package:legava/data/entities/book_highlight.dart'; // BookHighlight
import 'package:legava/helpers/highlight/highlight_line_range.dart'; // LineHighlightRange, LineManualHighlight
import 'package:legava/helpers/highlight/highlight_segments.dart'; // buildSegments

import 'package:legava/helpers/highlight/highlight_style.dart'; // HighlightStyle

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

  /// 本行覆盖的手动标注（行内字符索引），供命中测试用
  ///
  /// 由 ChapterProvider 在映射高亮时填入。注意它**不参与绘制**——绘制用的是
  /// [highlightRanges]。
  List<LineManualHighlight> manualHighlights;

  /// 命中测试：返回覆盖第 [index] 个字符的标注（最靠后的一条优先）
  ///
  /// 取"最后一条"与绘制顺序一致：视觉上叠在最上面的是后画的。
  BookHighlight? manualHighlightAt(int index) {
    for (var i = manualHighlights.length - 1; i >= 0; i--) {
      final m = manualHighlights[i];
      if (index >= m.start && index < m.end) return m.highlight;
    }
    return null;
  }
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

  /// 本行的高亮区间（**行内**字符索引，起点含终点不含）
  ///
  /// 由整章命中区间经 [rangesForLine] 映射而来。为空表示该行无高亮，
  /// 绘制走原有的单样式整行路径——**不会**因此退回逐列绘制。
  List<LineHighlightRange> highlightRanges;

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
    this.highlightRanges = const <LineHighlightRange>[],
    this.manualHighlights = const <LineManualHighlight>[],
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
    // fontMetrics 是 FontMetrics 对象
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
    // 有高亮时必须走**整行绘制**：高亮是用 TextSpan 树实现的，而逐列绘制
    // （TextColumn.draw）完全不看 highlightRanges，画不出任何效果。
    //
    // 不能沿用 checkFastDraw() 的 optimizeRender 条件——该开关默认关闭，
    // 照它判断的话高亮代码永远不会执行（实测"设了规则却没高亮"即由此而来）。
    // 这里只放宽这一条；其余安全条件保留：有图片/段评列、行超出、msg 页
    // 仍走逐列，避免整行绘制在这些场景下画错。
    if (shouldUseWholeLineDraw()) {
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
      // 字重/字体统一走 ChapterProvider 的静态入口：排版侧（_calculateTextHeight）
      // 与绘制侧必须同源，否则会出现「量的是粗体、画的是细体」错位。
      // 标题优先用 titleBold，-1 时按 legacy 规则由 textBold 派生。
      final fontWeight = isTitle
          ? ChapterProvider.titleFontWeightOf(
              ReadBookConfig().titleBold,
              textBold,
            )
          : ChapterProvider.textFontWeightOf(textBold);
      final fontFamily = isTitle
          ? ChapterProvider.titleFontFamily
          : ChapterProvider.textFontFamily;

      final baseStyle = TextStyle(
        fontSize: fontSize,
        fontWeight: fontWeight,
        fontFamily: fontFamily,
        color: Color(textColor),
        letterSpacing: letterSpacing + extraLetterSpacing,
        // 对应原项目 TextLine.fastDrawTextLine Line 201-202
        // 当 wordSpacing != 0 时应用到 paint，使整行文本的字间距与列位置匹配
        wordSpacing: wordSpacing != 0.0 ? wordSpacing : null,
      );

      // 有高亮时拼成 TextSpan 树：整行仍然只有一次 layout + 一次 paint，
      // 不需要退回逐列绘制（那是 N 次 layout + N 次 paint）。
      final span = _buildLineSpan(baseStyle);

      final painter = TextPainter(
        text: span,
        textDirection: TextDirection.ltr,
      );
      painter.layout();

      // 填充带必须画在文字**之前**，否则会盖住字形
      _drawHighlightBands(
        canvas,
        painter,
        fontSize,
        startX + offsetX,
        fontMetrics: fontMetrics,
      );
      // 下划线必须手绘：TextStyle.decoration 只有实线一种
      _drawHighlightUnderlines(
        canvas,
        painter,
        startX + offsetX,
        baseline: lineBase - lineTop,
        descent: fontMetrics?.descent ?? 0.0,
        fallbackColor: textColor,
      );

      painter.paint(canvas, Offset(startX + offsetX, y));

      // 边框与着重号画在文字**之后**（文字之前会被字盖住；它们都在字形外侧，
      // 覆盖到字形边缘才是上游的效果）
      _drawHighlightDecorations(
        canvas,
        painter,
        startX + offsetX,
        baseline: lineBase - lineTop,
        fontMetrics: fontMetrics,
        fallbackColor: textColor,
      );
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

  /// 屏幕像素密度（dp ↔ px 的换算系数）
///
/// TextLine 拿不到 BuildContext，因此直接向 PlatformDispatcher 取。
/// 取不到时退回 1.0，保证不会因异常影响绘制。
double get _density {
  final views = ui.PlatformDispatcher.instance.views;
  if (views.isEmpty) return 1.0;
  final dpr = views.first.devicePixelRatio;
  return dpr > 0 ? dpr : 1.0;
}

/// 是否用「整行一次绘制」而非逐列绘制
  ///
  /// 有高亮时**必须**走整行：高亮靠 TextSpan 树实现，逐列绘制完全不看
  /// highlightRanges，画不出任何效果。这一条不能受 `optimizeRender` 开关
  /// 影响——该开关默认关闭，若沿用 [checkFastDraw] 会导致高亮永远不生效。
  ///
  /// 只放宽这一条，其余安全条件保留：有图片/段评列、行超出、msg 页仍逐列。
  bool shouldUseWholeLineDraw() {
    if (highlightRanges.isNotEmpty &&
        onlyTextColumn &&
        !isImage &&
        !exceed &&
        !textPage.isMsgPage) {
      return true;
    }
    return checkFastDraw();
  }

  /// 构造整行的 TextSpan（无高亮时为单样式，有高亮时为 span 树）
  TextSpan _buildLineSpan(TextStyle base) {
    if (highlightRanges.isEmpty) {
      return TextSpan(text: text.substring(indentSize), style: base);
    }
    final children = <InlineSpan>[];
    for (final seg in buildSegments(text, highlightRanges)) {
      // 缩进部分不绘制，需把区间裁剪到 [indentSize, text.length)
      final start = seg.start < indentSize ? indentSize : seg.start;
      final end = seg.end > text.length ? text.length : seg.end;
      if (end <= start) continue;
      children.add(TextSpan(
        text: text.substring(start, end),
        style: seg.style.isEmpty ? base : _mergeStyle(base, seg.style),
      ));
    }
    if (children.isEmpty) {
      return TextSpan(text: text.substring(indentSize), style: base);
    }
    return TextSpan(children: children);
  }

  /// 把高亮样式叠加到基础文字样式上
  ///
  /// 只覆盖"已开启"的通道：值为 0 / false / null 的保持基础样式不变。
  TextStyle _mergeStyle(TextStyle base, HighlightStyle hl) => base.copyWith(
        color: hl.textColor != 0 ? Color(hl.textColor) : null,
        fontWeight: hl.bold ? FontWeight.bold : null,
        fontStyle: hl.italic ? FontStyle.italic : null,
        fontSize: hl.resolvedFontSize,
        letterSpacing: hl.resolvedLetterSpacing,
        decoration: _decorationOf(hl),
        decorationColor: _decorationColorOf(hl),
        shadows: hl.shadow == null
            ? null
            : [
                Shadow(
                  color: Color(hl.shadow!.color),
                  blurRadius: hl.shadow!.radius,
                  offset: Offset(hl.shadow!.dx, hl.shadow!.dy),
                ),
              ],
      );

  /// 删除线（Flutter 的 TextDecoration.lineThrough 是直线，够用）
  ///
  /// 下划线**不在这里处理**：Flutter 的 TextDecoration 只有 underline 一种，
  /// 无法表达波浪/虚线/点线/双线，必须自己在 Canvas 上画，见
  /// [_drawHighlightUnderlines]。
  TextDecoration? _decorationOf(HighlightStyle hl) =>
      hl.strike != null ? TextDecoration.lineThrough : null;

  /// 把行内区间换算到**去掉缩进后的文本坐标**
  ///
  /// `highlightRanges` 的下标含首行缩进，而绘制用的 [text] 与 TextPainter
  /// 都不含缩进，因此要先平移。区间可能是重叠的（多条规则命中同一处），
  /// 这里**不合并**——合并交给 [buildSegments]。
  List<LineHighlightRange> _shiftedRanges() {
    final result = <LineHighlightRange>[];
    // 行的有效终点是 charSize（= 缩进 + text.length）。
    //
    // 之前拿 text.length 当上界，而 text **不含**缩进，于是区间被多截掉
    // indentSize 个字符 —— 表现为"高亮少最后一字"（行尾附近最明显）。
    final lineEnd = indentSize + text.length;
    for (final r in highlightRanges) {
      final start =
          (r.start < indentSize ? indentSize : r.start) - indentSize;
      final end = (r.end > lineEnd ? lineEnd : r.end) - indentSize;
      if (end <= start) continue;
      result.add(
        LineHighlightRange(
          start: start < 0 ? 0 : start,
          end: end,
          style: r.style,
          ruleId: r.ruleId,
        ),
      );
    }
    return result;
  }

  /// 手绘下划线（实线 / 双线 / 虚线 / 点线 / 波浪）
  ///
  /// 不用 TextStyle.decoration 的原因见 [_decorationOf]。这里按上游
  /// HighlightDraw 的做法直接用 Canvas 绘制，波浪线的采样点来自
  /// [HighlightGeometry.wavePoints]。
  void _drawHighlightUnderlines(
    Canvas canvas,
    TextPainter painter,
    double originX, {
    required double baseline,
    required double descent,
    required int fallbackColor,
  }) {
    if (highlightRanges.isEmpty) return;
    final paint = Paint()..style = PaintingStyle.stroke;

    // 必须走**合并后的片段**，不能直接遍历 highlightRanges：
    // 两条规则命中同一段文字时会产生两个重叠区间，逐区间各画一条线就成了
    // 「实线 + 波浪线叠加」。实线重叠看不出来，波浪线叠加就很明显。
    // buildSegments 会把重叠区间切成互不重叠的片段并合并样式。
    for (final range in buildSegments(text, _shiftedRanges())) {
      final underline = range.style.underline;
      // 对应原项目 .takeIf { it.width > 0f }：线宽为 0 时整条不画
      if (underline == null || underline.width <= 0) continue;
      final start = range.start;
      final end = range.end;
      if (end <= start) continue;

      final boxes = painter.getBoxesForSelection(
        TextSelection(baseOffset: start, extentOffset: end),
      );
      if (boxes.isEmpty) continue;

      // 颜色优先级：下划线自身 > 规则的文字色 > 正文颜色
      final color = underline.color != 0
          ? underline.color
          : (range.style.textColor != 0 ? range.style.textColor : fallbackColor);
      paint.color = Color(color);
      // 线宽与距离都是 dp，必须按屏幕密度换算成物理像素
      paint.strokeWidth = underline.width * _density;
      final offset = underline.distance * _density;

      // 纵向位置用**整章统一**的字体度量，不能用 box.bottom（那是按选区
      // 实测的，会逐行浮动）。
      //
      // baseline + descent 就是行盒下边界，线与它的关系由
      // ChapterProvider.underlineGeometryOf 统一决定：实线画在行盒内（贴着
      // descent 区域，与字底隔着整个 descent），波浪/双线画在行盒下方并留出
      // 间隙，其占用高度由排版预留。
      //
      // **必须与排版端共用一个函数**：各算一套时曾出现预留小于实际占用，
      // 末行线被页面 clipRect 裁掉。也正因如此，这里不再按行盒 height 做
      // 条件钳制——height 逐行不同会导致间距不一致。
      final geometry = ChapterProvider.underlineGeometryOf(underline);
      final y = baseline + descent + offset + geometry.$1;

      for (final box in boxes) {
        final left = originX + box.left;
        final right = originX + box.right;
        if (right <= left) continue;

        switch (underline.kind) {
          case HighlightUnderlineKind.solid:
            canvas.drawLine(Offset(left, y), Offset(right, y), paint);
            break;

          case HighlightUnderlineKind.double:
            // 对应原项目：separation = width + 1f.dpToPx()，两条线画在
            // y ± separation/2 —— **以 y 为中心**，不是从 y 往下排两条。
            final separation = paint.strokeWidth + _density;
            canvas.drawLine(
              Offset(left, y - separation / 2),
              Offset(right, y - separation / 2),
              paint,
            );
            canvas.drawLine(
              Offset(left, y + separation / 2),
              Offset(right, y + separation / 2),
              paint,
            );
            break;

          case HighlightUnderlineKind.dashed:
            // 对应原项目：dashLength = 6dp，step = dashLength + 4dp
            final dash = 6.0 * _density;
            final dashedStep = dash + 4.0 * _density;
            var x = left;
            while (x < right) {
              final stop = x + dash > right ? right : x + dash;
              canvas.drawLine(Offset(x, y), Offset(stop, y), paint);
              x += dashedStep;
            }
            break;

          case HighlightUnderlineKind.dotted:
            // 对应原项目：画**圆点**（fillPaint），半径 = width/2，步进 3.5dp，
            // 圆心从 x0 + radius 开始。不是画短线段。
            final radius = paint.strokeWidth / 2;
            final dotPaint = Paint()
              ..color = paint.color
              ..style = PaintingStyle.fill;
            var center = left + radius;
            while (center <= right) {
              canvas.drawCircle(Offset(center, y), radius, dotPaint);
              center += 3.5 * _density;
            }
            break;

          case HighlightUnderlineKind.wavy:
            // 采样步长取波长的 1/8：原来是 1/3（一个周期只 3 个点），画出来是
            // 折线，再被粗描边一糊就成了「实线 + 波浪」的观感；而且命中很短时
            // 只有 2 个点，直接退化成一条直线。
            //
            // 振幅与排版端共用同一个函数，见 ChapterProvider.underlineAmplitudeOf。
            final wavelength = 6 * _density;
            final points = HighlightGeometry.wavePoints(
              left,
              right,
              y,
              ChapterProvider.underlineAmplitudeOf(underline),
              wavelength,
              wavelength / 8,
            );
            if (points.length < 4) break;
            final path = Path()..moveTo(points[0], points[1]);
            for (var i = 2; i + 1 < points.length; i += 2) {
              path.lineTo(points[i], points[i + 1]);
            }
            canvas.drawPath(path, paint);
            break;
        }
      }
    }
  }

  Color? _decorationColorOf(HighlightStyle hl) {
    if (hl.underline != null && hl.underline!.color != 0) {
      return Color(hl.underline!.color);
    }
    if (hl.strike != null && hl.strike!.color != 0) {
      return Color(hl.strike!.color);
    }
    return null;
  }

  /// 绘制高亮的背景填充带（对应原项目 HighlightDraw 的填充部分）
  ///
  /// 用 [TextPainter.getBoxesForSelection] 取每个区间的实际横向范围，避免
  /// 自己按字符宽度累加——那样遇到字距、标点压缩就会错位。
  void _drawHighlightBands(
    Canvas canvas,
    TextPainter painter,
    double fontSize,
    double originX, {
    required FontMetrics? fontMetrics,
  }) {
    if (highlightRanges.isEmpty) return;
    final baseline = lineBase - lineTop;
    final paint = Paint()..style = PaintingStyle.fill;

    // 填充带要锚定到**字形盒**，而不是行盒。
    //
    // 上游的 height 是 contentPaint.textHeight（= descent - ascent，字体度量），
    // 而 legava 的行盒用的是 Flutter 的 preferredLineHeight —— 它比字体度量
    // 高出一截。若照行盒算，矩形填充就会铺满整段行距，明显高于文字。
    //
    // 因此这里以字形盒为基准调用 fillBand（baseline 取「盒顶到基线」的距离），
    // 再把结果平移回行内坐标。这样六种形状都与上游逐值一致，且与 legava 的
    // 行高取值无关。
    final box = _glyphBox(baseline, fontMetrics);
    final lineHeight = box.height;

    // 同 _drawHighlightUnderlines：走合并后的片段，避免重叠区间把半透明
    // 填充叠深、也避免重复绘制。
    for (final range in buildSegments(text, _shiftedRanges())) {
      if (range.style.fill == 0) continue;
      final start = range.start;
      final end = range.end;
      if (end <= start) continue;

      final boxes = painter.getBoxesForSelection(
        TextSelection(baseOffset: start, extentOffset: end),
      );
      if (boxes.isEmpty) continue;

      final style = range.style;
      final shape = style.resolvedFillShape;
      // dp 必须按屏幕密度换算：写死 1.0 会让高 DPI 设备上的填充带
      // 上下留白偏小，看起来像"高亮只有细细一条"
      final raw = HighlightGeometry.fillBand(
        baseline - box.top, // 相对字形盒顶的基线
        fontSize,
        lineHeight,
        shape,
        _density,
      );
      // 平移回行内坐标
      final band = HighlightBand(raw.top + box.top, raw.bottom + box.top);

      // 逐字横向边界 + 墨迹范围：只有胶囊需要（墨迹感知的端头半径）
      final charLefts = <double>[];
      final charRights = <double>[];
      if (shape == HighlightFillShape.pill) {
        for (var i = range.start; i < range.end && charLefts.length < 64; i++) {
          final cb = painter.getBoxesForSelection(
            TextSelection(baseOffset: i, extentOffset: i + 1),
          );
          for (final b in cb) {
            charLefts.add(originX + b.left);
            charRights.add(originX + b.right);
          }
        }
      }
      // 墨迹近似：Flutter 无逐字 ink，用字体度量的字形盒（保守方向）
      final inkTop = baseline + (fontMetrics?.ascent ?? 0.0);
      final inkBottom = baseline + (fontMetrics?.descent ?? 0.0);

      for (final box in boxes) {
        final left = originX + box.left;
        final right = originX + box.right;
        if (right <= left || band.height <= 0) continue;
        _drawFillRun(
          canvas,
          paint,
          left: left,
          right: right,
          top: band.top,
          bottom: band.bottom,
          fill: style.fill,
          shape: shape,
          pillPaddingScale: style.resolvedPillPaddingScale,
          inkTop: inkTop,
          inkBottom: inkBottom,
          charLefts: charLefts,
          charRights: charRights,
        );
      }
    }
  }

  /// 画一段填充（对应原项目 HighlightDraw.drawFillRun）
  ///
  /// 六种形状的纵向范围由 [HighlightGeometry.fillBand] 决定，这里只负责形状
  /// 本身。对应上游：
  /// - rectangle / half / baseline：都是矩形，区别只在 fillBand 算出的上下边界
  /// - rounded：圆角 3dp
  /// - marker：横向渐变（两端透明）+ 四角半径各异的圆角矩形
  /// - pill：半透明胶囊 + 1dp 描边（用 even-odd 双路径保证描边在边界内）
  void _drawFillRun(
    Canvas canvas,
    Paint paint, {
    required double left,
    required double right,
    required double top,
    required double bottom,
    required int fill,
    required HighlightFillShape shape,
    required double pillPaddingScale,
    required double inkTop,
    required double inkBottom,
    required List<double> charLefts,
    required List<double> charRights,
  }) {
    final rect = Rect.fromLTRB(left, top, right, bottom);

    switch (shape) {
      case HighlightFillShape.rectangle:
      case HighlightFillShape.half:
      case HighlightFillShape.baseline:
        paint
          ..shader = null
          ..color = Color(fill);
        canvas.drawRect(rect, paint);
        break;

      case HighlightFillShape.rounded:
        paint
          ..shader = null
          ..color = Color(fill);
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, Radius.circular(3 * _density)),
          paint,
        );
        break;

      case HighlightFillShape.marker:
        // 对应原项目：LinearGradient 两端取「去掉 alpha 的同色」做透明收尾，
        // 让马克笔笔迹两端渐隐而不是硬切。
        paint
          ..color = Color(fill)
          ..shader = ui.Gradient.linear(
            Offset(left, 0),
            Offset(right, 0),
            <Color>[
              Color(fill & 0x00FFFFFF),
              Color(fill),
              Color(fill),
              Color(fill & 0x00FFFFFF),
            ],
            const <double>[0.0, 0.04, 0.96, 1.0],
          );
        final unit = 2 * _density;
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            rect,
            topLeft: Radius.elliptical(unit, unit * 2),
            topRight: Radius.elliptical(unit * 2.5, unit),
            bottomRight: Radius.elliptical(unit * 1.5, unit * 2),
            bottomLeft: Radius.elliptical(unit * 2, unit),
          ),
          paint,
        );
        paint.shader = null;
        break;

      case HighlightFillShape.pill:
        _drawPill(
          canvas,
          paint,
          rect: rect,
          fill: fill,
          paddingScale: pillPaddingScale,
          inkTop: inkTop,
          inkBottom: inkBottom,
          charLefts: charLefts,
          charRights: charRights,
        );
        break;
    }
  }

  /// 把胶囊的左右边界从非文本列（图片）上挪开
  ///
  /// 对应原项目 TextLine.drawHighlightFills Line 519-536：外扩之后向前后遍历
  /// 列，遇到不是文本列的就把它挡在外面。图片列没有"字"可衬，胶囊压上去会
  /// 盖住图片边缘。
  @visibleForTesting
  (double, double) avoidNonTextColumns(
    double left,
    double right,
    double runStart,
    double runEnd,
  ) {
    var l = left;
    var r = right;
    for (final column in columns) {
      // 只关心与外扩后区间相交的列
      if (column.end <= l || column.start >= r) continue;
      // 文本列可以覆盖（胶囊衬在字下面正是想要的效果）
      if (column is TextColumn) continue;
      if (column.start < runStart) {
        // 位于标注左侧：把左边界推到它之后
        if (column.end > l) l = column.end;
      } else if (column.end > runEnd) {
        // 位于标注右侧：把右边界收到它之前
        if (column.start < r) r = column.start;
      }
    }
    return (l, r);
  }

  /// 胶囊填充（对应原项目 FillShape.PILL）
  ///
  /// 主体是半透明（alpha × 0.35）的胶囊，再叠一圈 1dp 的同色描边。描边用
  /// **even-odd 的双路径**（外轮廓 + 内缩一圈的轮廓）填出来，而不是给胶囊
  /// 描边——后者在横向压扁时线宽会探到墨迹里。
  ///
  /// 对齐上游的两处细节：
  /// 1. 左右外扩后会**避开非文本列**（图片等），胶囊不压到图片上
  /// 2. 端头半径按**墨迹边界**收缩（pillRadiusX），墨迹离端头不足一个描边
  ///    宽度时半径归零，避免圆角切到字
  ///
  /// 平台差异：Flutter 拿不到**逐字**墨迹（TextPainter 只给行盒/选区盒，
  /// 没有 Android `getTextBounds` 那样的 ink 矩形），因此墨迹用字体度量
  /// （ascent..descent）近似。这是保守方向：只用得到"字有多高"，不会低估。
  void _drawPill(
    Canvas canvas,
    Paint paint, {
    required Rect rect,
    required int fill,
    required double paddingScale,
    required double inkTop,
    required double inkBottom,
    required List<double> charLefts,
    required List<double> charRights,
  }) {
    final radiusY = rect.height / 2;
    final padding = radiusY * paddingScale;

    // 1) 先外扩，再避开非文本列（对应原项目 Line 519-536）
    var left = rect.left - padding;
    var right = rect.right + padding;
    final clamped = avoidNonTextColumns(left, right, rect.left, rect.right);
    left = clamped.$1;
    right = clamped.$2;
    if (right <= left) return;

    // 2) 墨迹感知的端头半径（对应原项目 Line 537-562）
    final border = 1 * _density;
    var leftRadius = padding;
    var rightRadius = padding;
    for (var i = 0; i < charLefts.length && i < charRights.length; i++) {
      leftRadius = math.min(
        leftRadius,
        HighlightGeometry.pillRadiusX(
          padding,
          charLefts[i] - left,
          inkTop,
          inkBottom,
          rect.top,
          rect.bottom,
          border,
        ),
      );
      rightRadius = math.min(
        rightRadius,
        HighlightGeometry.pillRadiusX(
          padding,
          right - charRights[i],
          inkTop,
          inkBottom,
          rect.top,
          rect.bottom,
          border,
        ),
      );
    }

    // 端头半径之和超过宽度时按比例压缩（对应原项目 radiusScale）
    final total = leftRadius + rightRadius;
    if (total > 1 && right - left < total) {
      final scale = (right - left) / total;
      leftRadius *= scale;
      rightRadius *= scale;
    }

    paint
      ..shader = null
      ..color = _scaleAlpha(fill, 0.35);
    canvas.drawRRect(
      _pillRRect(left, rect.top, right, rect.bottom, leftRadius, rightRadius,
          radiusY),
      paint,
    );

    // border 已在上面算过（墨迹感知用），这里直接用
    if (right - left > border * 2 && rect.height > border * 2) {
      final innerRadiusY = (radiusY - border) < 0 ? 0.0 : radiusY - border;
      var innerLeft = (leftRadius - border) < 0 ? 0.0 : leftRadius - border;
      var innerRight = (rightRadius - border) < 0 ? 0.0 : rightRadius - border;
      final innerTotal = innerLeft + innerRight;
      final available = right - left - border * 2;
      if (innerTotal > 1 && available < innerTotal) {
        final s = available / innerTotal;
        innerLeft *= s;
        innerRight *= s;
      }
      final path = ui.Path()..fillType = ui.PathFillType.evenOdd;
      path.addRRect(_pillRRect(
          left, rect.top, right, rect.bottom, leftRadius, rightRadius,
          radiusY));
      path.addRRect(_pillRRect(
        left + border,
        rect.top + border,
        right - border,
        rect.bottom - border,
        innerLeft,
        innerRight,
        innerRadiusY,
      ));
      paint.color = Color(fill);
      canvas.drawPath(path, paint);
    }
  }

  static RRect _pillRRect(
    double left,
    double top,
    double right,
    double bottom,
    double leftRadius,
    double rightRadius,
    double radiusY,
  ) =>
      RRect.fromLTRBAndCorners(
        left,
        top,
        right,
        bottom,
        topLeft: Radius.elliptical(leftRadius, radiusY),
        topRight: Radius.elliptical(rightRadius, radiusY),
        bottomRight: Radius.elliptical(rightRadius, radiusY),
        bottomLeft: Radius.elliptical(leftRadius, radiusY),
      );

  /// 按比例缩放颜色的 alpha（对应原项目 scaleAlpha）
  static Color _scaleAlpha(int color, double factor) {
    final a = ((color >> 24) & 0xFF) * factor;
    return Color((color & 0x00FFFFFF) | ((a.round() & 0xFF) << 24));
  }

  /// 绘制边框与着重号（对应原项目 HighlightDraw.drawRun 的 box 部分与
  /// drawEmphasis）
  ///
  /// 删除线不在这里：legava 走 TextStyle.decoration = lineThrough，由
  /// Flutter 画在中线上，与上游 strikeY 的差别很小。
  void _drawHighlightDecorations(
    Canvas canvas,
    TextPainter painter,
    double originX, {
    required double baseline,
    required FontMetrics? fontMetrics,
    required int fallbackColor,
  }) {
    if (highlightRanges.isEmpty) return;
    // 注意别叫 box：下面 `final box = style.box` 会遮蔽它
    final glyphBox = _glyphBox(baseline, fontMetrics);
    final ascent = fontMetrics?.ascent ?? 0.0;
    final descent = fontMetrics?.descent ?? 0.0;

    for (final range in buildSegments(text, _shiftedRanges())) {
      final style = range.style;
      if (style.box == null && style.emphasis == null) continue;

      final boxes = painter.getBoxesForSelection(
        TextSelection(baseOffset: range.start, extentOffset: range.end),
      );
      if (boxes.isEmpty) continue;

      final box = style.box;
      if (box != null) {
        final stroke = 1.5 * _density;
        final paint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..color = Color(box.color != 0 ? box.color : fallbackColor);
        final inset = stroke / 2;
        // 与填充带同理：以字形盒为基准算，再平移回行内坐标
        final top = HighlightGeometry.glyphTop(
              baseline - glyphBox.top,
              ascent,
              glyphBox.height,
            ) +
            inset +
            glyphBox.top;
        final bottom = HighlightGeometry.glyphBottom(
              baseline - glyphBox.top,
              descent,
              glyphBox.height,
            ) -
            inset +
            glyphBox.top;
        for (final b in boxes) {
          final left = originX + b.left + inset;
          final right = originX + b.right - inset;
          if (right <= left || bottom <= top) continue;
          canvas.drawRect(Rect.fromLTRB(left, top, right, bottom), paint);
        }
      }

      final emphasis = style.emphasis;
      if (emphasis != null) {
        final radius = 1.6 * _density;
        final paint = Paint()
          ..style = PaintingStyle.fill
          ..color = Color(emphasis.color != 0 ? emphasis.color : fallbackColor);
        // 对应原项目：圆点画在**行底部**，y = height - radius - 0.5dp
        final cy = height - radius - 0.5 * _density;
        // 上游是**逐字**一个点；legava 的区间可能覆盖多个字，因此按字符逐个
        // 取横向范围，否则整段只在正中画一个点。
        for (var i = range.start; i < range.end; i++) {
          final charBoxes = painter.getBoxesForSelection(
            TextSelection(baseOffset: i, extentOffset: i + 1),
          );
          for (final b in charBoxes) {
            canvas.drawCircle(
              Offset(originX + (b.left + b.right) / 2, cy),
              radius,
              paint,
            );
          }
        }
      }
    }
  }

  /// 字形盒（字体度量的 ascent..descent），对应上游的 contentPaint.textHeight
  ///
  /// [FontMetrics.ascent] 存的是**负值**（Android 约定），因此盒顶是
  /// `baseline + ascent`、盒底是 `baseline + descent`。
  ///
  /// 取不到度量时退回行盒，保证不因缺度量导致填充消失。
  HighlightBand _glyphBox(double baseline, FontMetrics? fm) {
    final top = baseline + (fm?.ascent ?? 0.0);
    final bottom = baseline + (fm?.descent ?? 0.0);
    if (bottom <= top) return HighlightBand(0, height);
    return HighlightBand(top, bottom);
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
