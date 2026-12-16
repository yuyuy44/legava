import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart'; // Canvas
import 'package:legava/view_models/read/page/entities/column/base_column.dart';
import 'package:legava/view_models/read/page/entities/column/text_column.dart';
import 'package:legava/view_models/read/page/entities/text_page.dart';
import 'package:legava/utils/canvasrecorder/canvas_recorder.dart'; // CanvasRecorder
import 'package:legava/utils/font_loader_service.dart'; // FontLoaderService
import 'package:legava/view_models/read/page/provider/chapter_provider.dart'; // ChapterProvider
import 'package:legava/view_models/read/page/entities/font_metrics.dart'; // FontMetrics
import 'package:legava/helpers/config/app_config.dart'; // AppConfig
import 'package:legava/helpers/config/read_book_config.dart'; // ReadBookConfig
import 'package:legava/helpers/config/theme_config.dart'; // ThemeConfig
import 'package:legava/helpers/paint_pool.dart'; // PaintPool
import 'package:legava/view_models/read_book.dart'; // ReadBookNotifier (对应原项目 ReadBook)
import 'package:legava/helpers/highlight/highlight_deco_painter.dart'; // HighlightDecoPainter
import 'package:legava/helpers/highlight/highlight_fill_painter.dart'; // HighlightFillPainter
import 'package:legava/helpers/highlight/highlight_geometry.dart'; // HighlightGeometry
import 'package:legava/data/entities/book_highlight.dart'; // BookHighlight
import 'package:legava/helpers/highlight/highlight_line_range.dart'; // LineHighlightRange, LineManualHighlight
import 'package:legava/helpers/highlight/highlight_segments.dart'; // buildSegments

import 'package:legava/helpers/highlight/highlight_style.dart'; // HighlightStyle
import 'package:legava/helpers/highlight/highlight_underline_painter.dart'; // HighlightUnderlinePainter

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

  /// 是否为章节编号行（splitChapterTitle 开启时的第一段）
  ///
  /// 对应上游 TextLine.isTitleNumber：编号行复用标题的字体/字重，
  /// 但字号、颜色、行距都走独立的 titleNumber* 配置。
  bool isTitleNumber;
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

  /// 当前行实际使用的画笔：编号 > 标题 > 正文
  TextPainter? get effectivePaint => isTitleNumber
      ? ChapterProvider.titleNumberPaint
      : isTitle
      ? ChapterProvider.titlePaint
      : ChapterProvider.contentPaint;

  /// 当前行实际使用的字体度量
  FontMetrics? get effectiveFontMetrics => isTitleNumber
      ? ChapterProvider.titleNumberPaintFontMetrics
      : isTitle
      ? ChapterProvider.titlePaintFontMetrics
      : ChapterProvider.contentPaintFontMetrics;

  /// 当前行文字颜色（强调色 > 编号色 > 标题色 > 正文色）
  ///
  /// 上游 TextLine.textColor：编号色为 0 时跟随正文色（不是标题色）。
  int resolvedTextColor(ReadBookConfig cfg) {
    if (isReadAloud || searchResultColumnCount > 0) {
      return ThemeConfig.getAccentColor();
    }
    if (isTitleNumber) {
      return cfg.titleNumberColor != 0 ? cfg.titleNumberColor : cfg.textColor;
    }
    if (isTitle && cfg.titleColor != 0) return cfg.titleColor;
    return cfg.textColor;
  }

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
    this.isTitleNumber = false,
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
  void upTopBottom(
    double durY,
    double textHeight,
    dynamic fontMetrics, {
    double halfLeading = 0.0,
  }) {
    // 原项目 Line 94-96：行盒只包住字形（ascent+descent），
    // 额外行距全部堆在行盒下方 → 顶部字形（引号等）贴到上一行。
    // Flutter 侧把行盒扩到完整行距、baseline 下移半份，上下均分 leading。
    lineTop = ChapterProvider.paddingTop.toDouble() + durY;
    lineBottom = lineTop + textHeight + halfLeading * 2;

    // 对应原项目 Line 96: lineBase = lineBottom - fontMetrics.descent
    if (fontMetrics is FontMetrics) {
      lineBase = lineBottom - fontMetrics.descent - halfLeading;
    } else {
      lineBase = lineBottom - halfLeading;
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
      // 挤压行：连续未挤压的字合并成段、一次绘制（见 drawSegmented）。
      // 逐列绘制时每个字都要新建一次 TextPainter，layout 是主要开销，
      // 翻页动画每帧重绘会明显卡顿。
      if (compressedPunctuation) {
        drawSegmented(view, canvas);
      } else {
        // 遍历所有列，调用列的 draw 方法（对应原项目 Line 159-161）
        for (final column in columns) {
          column.draw(view, canvas);
        }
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
  /// 挤压行的分段绘制
  ///
  /// 连续未挤压的字合并成一段、用一次 TextPainter 绘制，被挤压的标点
  /// （drawOffset != 0）仍单独绘制以应用字形内移。这样一行通常只需 4 次左右
  /// 绘制调用，而不是逐列的 30 次——翻页动画每帧重绘时差别明显。
  ///
  /// 合并前校验段的自然排版宽度与列宽之和是否一致：中英混排可能因 kerning
  /// 对不上，此时该段退回逐列绘制，宁可慢也不画错。
  void drawSegmented(dynamic view, Canvas canvas) {
    var i = 0;
    while (i < columns.length) {
      final column = columns[i];
      // 非文本列（图片等）或已挤压的字：单独绘制
      if (column is! TextColumn ||
          column.drawOffset != 0.0 ||
          column.selected ||
          column.isSearchResult) {
        column.draw(view, canvas);
        i++;
        continue;
      }

      // 收集连续可合并的文本列
      var j = i;
      final buffer = StringBuffer();
      while (j < columns.length) {
        final c = columns[j];
        if (c is! TextColumn ||
            c.drawOffset != 0.0 ||
            c.selected ||
            c.isSearchResult) {
          break;
        }
        buffer.write(c.charData);
        j++;
      }

      final text = buffer.toString();
      final startX = columns[i].start;
      final expected = columns[j - 1].end - startX;
      final actual = _measureSpanWidth(text);

      if (text.isEmpty || (actual - expected).abs() > 0.5) {
        // 宽度对不上（或空段）：退回逐列，保证不错位
        for (var k = i; k < j; k++) {
          columns[k].draw(view, canvas);
        }
      } else {
        _drawSpanText(text, startX, canvas);
      }
      i = j;
    }
  }

  /// 测量一段文字按当前样式的自然排版宽度
  double _measureSpanWidth(String text) {
    final painter = TextPainter(
      text: _spanFor(text),
      textDirection: TextDirection.ltr,
    )..layout();
    return painter.width;
  }

  /// 用一次绘制画出一段连续文字
  void _drawSpanText(String text, double startX, Canvas canvas) {
    final painter = TextPainter(
      text: _spanFor(text),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, Offset(startX, _columnTextTop()));
  }

  /// 与 TextColumn.draw 完全一致的文本样式，保证宽度与位置对得上
  TextSpan _spanFor(String text) {
    final base = effectivePaint?.text?.style;
    final textColor = resolvedTextColor(ReadBookConfig());
    final letterSpacing = ReadBookConfig.instance.config.letterSpacing;
    return TextSpan(
      text: text,
      style: TextStyle(
        fontSize: base?.fontSize ?? 16.0,
        fontWeight: base?.fontWeight,
        // 字体必须与逐列路径一致：漏传会让挤压行回退系统字体，
        // 与相邻标点字形/基线不同（iOS 真机表现为标点错位重叠）
        fontFamily: base?.fontFamily,
        fontFamilyFallback: base?.fontFamilyFallback,
        wordSpacing: base?.wordSpacing,
        color: Color(textColor),
        letterSpacing: letterSpacing,
      ),
    );
  }

  /// 文本在行内的顶部偏移（与 TextColumn.draw 的 y 计算一致）
  double _columnTextTop() {
    final fontMetrics = effectiveFontMetrics;
    return (lineBase - lineTop) + (fontMetrics?.ascent ?? 0);
  }

  void fastDrawTextLine(dynamic view, Canvas canvas) {
    // 获取文字颜色（对应原项目 Line 186-190）
    final textColor = resolvedTextColor(ReadBookConfig.instance);

    // 获取字体度量（对应原项目 Line 181-185）
    final fontMetrics = effectiveFontMetrics;

    // 计算 Y 坐标（与 TextColumn.draw 一致）
    final y = (lineBase - lineTop) + (fontMetrics?.ascent ?? 0);

    // 计算 X 偏移（对应原项目 Line 196-205）
    // 原项目: val offsetX = if (atLeastApi35) letterSpacingHalf else extraLetterSpacingOffsetX
    // Flutter 无 API 级别概念，使用 extraLetterSpacingOffsetX
    final offsetX = extraLetterSpacingOffsetX;

    // 绘制整行文本（对应原项目 Line 205: canvas.drawText(text, indentSize, text.length, startX + offsetX, lineBase - lineTop, paint)）
    final drawText = indentSize < text.length ? text.substring(indentSize) : '';
    if (drawText.isNotEmpty) {
      final letterSpacing = ReadBookConfig.instance.config.letterSpacing;
      final fontSize = effectivePaint?.text?.style?.fontSize ?? 16.0;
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

      final painter = TextPainter(text: span, textDirection: TextDirection.ltr);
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
  /// 本行是否有被挤压的标点（对应原项目 TextLine.compressedPunctuation）
  ///
  /// 挤压过的列窄于字宽，整行一次性绘制会按原字宽排字、绘制偏移不生效，
  /// 因此必须退回逐列绘制。
  bool compressedPunctuation = false;

  /// 本行是否有悬挂到缩进内的段首标点（对应原项目 TextLine.hangingPunctuation）
  ///
  /// 悬挂标点的列位于缩进区内，整行一次性绘制会从 startX 起排字、
  /// 把它画回正文起点，因此与挤压一样必须退回逐列绘制。
  bool hangingPunctuation = false;

  bool shouldUseWholeLineDraw() {
    // 高亮优先：高亮靠 TextSpan 树实现，逐列绘制完全不看 highlightRanges，
    // 画不出任何效果。所以即使本行有挤压，也优先保证高亮可见 ——
    // 挤压让出的宽度在断行时已经生效（一行多排下一个字），这里只是字形内移
    // 让位于高亮。
    if (highlightRanges.isNotEmpty &&
        onlyTextColumn &&
        !isImage &&
        !exceed &&
        !textPage.isMsgPage) {
      return true;
    }
    // 挤压行退回逐列，否则整行按原字宽排字，绘制偏移不生效
    // （对应上游 textLine.compressedPunctuation 的处理）
    if (compressedPunctuation) return false;
    // 悬挂行同理：悬挂标点画在缩进区内，整行绘制会把它画回正文起点
    if (hangingPunctuation) return false;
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
      children.add(
        TextSpan(
          text: text.substring(start, end),
          style: seg.style.isEmpty ? base : _mergeStyle(base, seg.style),
        ),
      );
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
    // 高亮自定义字体（对应上游 resolvedFontPath → getHighlightTypeface）。
    // 字体由 ChapterProvider._loadHighlightFonts 在排版前异步加载，这里
    // 同步取已加载的 family；尚未加载完时为 null，加载完成触发重排后生效。
    fontFamily: hl.fontPath.isEmpty
        ? null
        : FontLoaderService().getFontFamily(hl.fontPath),
    fontSize: hl.resolvedFontSize,
    letterSpacing: hl.resolvedLetterSpacing == null
        ? null
        // 上游 letterSpacing 是 em 倍数（相对字号的比例，0.15 = 字号的
        // 15%），而 Flutter 的 TextStyle.letterSpacing 是**逻辑像素**。
        // 必须按字号换算：直接传 0.15 只会被当成 0.15 像素，肉眼完全看
        // 不出 —— 等于高亮字距这个功能形同虚设。
        : hl.resolvedLetterSpacing! *
              (hl.resolvedFontSize ?? base.fontSize ?? 14),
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
      final start = (r.start < indentSize ? indentSize : r.start) - indentSize;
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
          : (range.style.textColor != 0
                ? range.style.textColor
                : fallbackColor);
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

        // 线型绘制已提取到 HighlightUnderlinePainter：正文渲染与样式预览共用
        // 同一份，避免两处的波浪采样 / 双线居中 / 虚线步进各自漂移。
        HighlightUnderlinePainter.drawKind(
          canvas,
          paint,
          left: left,
          right: right,
          y: y,
          underline: underline,
          density: _density,
          amplitude: ChapterProvider.underlineAmplitudeOf(underline),
        );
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
      if (shape == HighlightFillShape.pill ||
          style.resolvedHorizontalPadding != null) {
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
        HighlightFillPainter.drawFillRun(
          canvas,
          paint,
          left: left,
          right: right,
          top: band.top,
          bottom: band.bottom,
          fill: style.fill,
          shape: shape,
          pillPaddingScale: style.resolvedPillPaddingScale,
          horizontalPadding: style.resolvedHorizontalPadding,
          density: _density,
          inkTop: inkTop,
          inkBottom: inkBottom,
          charLefts: charLefts,
          charRights: charRights,
          // 只有胶囊要避让图片列，其余形状不必遍历
          nonTextColumns: shape == HighlightFillShape.pill
              ? _nonTextColumns()
              : const [],
        );
      }
    }
  }

  // 填充绘制已提取到 HighlightFillPainter —— 正文渲染与样式预览共用同一份，
  // 见 lib/helpers/highlight/highlight_fill_painter.dart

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

  /// 非文本列（图片等），供 [HighlightFillPainter] 的胶囊避让使用
  ///
  /// 只取胶囊需要的 start/end，避免把行内的 Column 对象泄漏到绘制层。
  List<({double start, double end})> _nonTextColumns() {
    final result = <({double start, double end})>[];
    for (final column in columns) {
      if (column is TextColumn) continue;
      result.add((start: column.start, end: column.end));
    }
    return result;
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
        // 与填充带同理：以字形盒为基准算，再平移回行内坐标。
        // 描边的内缩在 HighlightDecoPainter 里做，这里传未内缩的边界。
        final top =
            HighlightGeometry.glyphTop(
              baseline - glyphBox.top,
              ascent,
              glyphBox.height,
            ) +
            glyphBox.top;
        final bottom =
            HighlightGeometry.glyphBottom(
              baseline - glyphBox.top,
              descent,
              glyphBox.height,
            ) +
            glyphBox.top;
        for (final b in boxes) {
          HighlightDecoPainter.drawBox(
            canvas,
            left: originX + b.left,
            right: originX + b.right,
            top: top,
            bottom: bottom,
            color: box.color != 0 ? box.color : fallbackColor,
            density: _density,
          );
        }
      }

      final emphasis = style.emphasis;
      if (emphasis != null) {
        final radius = 1.6 * _density;
        // 对应原项目：圆点画在**行底部**，y = height - radius - 0.5dp
        final cy = height - radius - 0.5 * _density;
        // 上游是**逐字**一个点；legava 的区间可能覆盖多个字，因此按字符逐个
        // 取横向范围，否则整段只在正中画一个点。
        final centers = <double>[];
        for (var i = range.start; i < range.end; i++) {
          final charBoxes = painter.getBoxesForSelection(
            TextSelection(baseOffset: i, extentOffset: i + 1),
          );
          for (final b in charBoxes) {
            centers.add(originX + (b.left + b.right) / 2);
          }
        }
        HighlightDecoPainter.drawEmphasis(
          canvas,
          centers: centers,
          cy: cy,
          radius: radius,
          color: emphasis.color != 0 ? emphasis.color : fallbackColor,
        );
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
  ///
  /// 绘制下划线（对应原项目 TextLine.drawUnderline Line 218-227）
  ///
  /// 线型/粗细/距离/颜色全部来自 ReadBookConfig 的下划线样式配置
  /// （对应上游 UNDERLINE_MODE_* 体系：1 实线 2 虚线 3 点线 4 双线
  /// 5 波浪线 6 双虚线）；绘制复用 [HighlightUnderlinePainter.drawKind]，
  /// 与高亮划线共用同一份线型实现，观感一致。
  void drawUnderline(Canvas canvas) {
    final cfg = ReadBookConfig.instance;
    final mode = cfg.underlineMode;
    if (mode <= 0) return;
    // 这两个开关上游同样只作为配置字段存在（没有设置 UI），供书源/迁移使用。
    // 此前本端只序列化不读取，导致关掉后正文/标题下划线仍然显示。
    if (isTitle ? !cfg.underlineTitleEnabled : !cfg.underlineBodyEnabled) {
      return;
    }

    final underline = HighlightUnderline(
      kind: switch (mode) {
        2 => HighlightUnderlineKind.dashed,
        3 => HighlightUnderlineKind.dotted,
        4 => HighlightUnderlineKind.double,
        5 => HighlightUnderlineKind.wavy,
        6 => HighlightUnderlineKind.doubleDashed,
        _ => HighlightUnderlineKind.solid,
      },
      color: cfg.underlineColorSet ? cfg.underlineColor : 0,
      width: cfg.underlineWidth,
      distance: cfg.underlineDistance,
    );

    // 颜色：未自定义时沿用旧的固定灰（PaintPool.underlinePaint），
    // 保持既有用户的观感；自定义过（underlineColorSet）才用配置色。
    final paint = ui.Paint()
      ..color = cfg.underlineColorSet
          ? ui.Color(underline.color)
          : PaintPool.underlinePaint.color
      ..strokeWidth = underline.width
      ..strokeCap = ui.StrokeCap.square;

    final lineY = height - 1.0 - underline.distance;
    final left = lineStart + indentWidth;
    final right = lineEnd;

    HighlightUnderlinePainter.drawKind(
      canvas,
      paint,
      left: left,
      right: right,
      y: lineY,
      underline: underline,
      density: _density,
      amplitude: ChapterProvider.underlineAmplitudeOf(underline),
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
      isTitleNumber: isTitleNumber,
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
