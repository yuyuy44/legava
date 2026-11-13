import 'package:material_ui/material_ui.dart'; // Colors, Canvas, Paint
import 'package:legava/helpers/config/read_book_config.dart'; // ReadBookConfig
import 'package:legava/helpers/config/theme_config.dart'; // ThemeConfig
import 'package:legava/helpers/paint_pool.dart'; // PaintPool
import 'package:legava/view_models/read/page/provider/chapter_provider.dart'; // ChapterProvider
import 'package:legava/view_models/read/page/entities/column/base_column.dart';

/// 文本列实体 - 对应原 Android 项目的 TextColumn.kt
class TextColumn extends BaseColumn {
  final String charData;

  /// 挤压过的标点在列内的绘制偏移（对应原项目 TextColumn.drawOffset）
  ///
  /// 列被裁窄后，字形按裁剪方向内移 —— 裁掉的始终是字框内的空白，字形本身
  /// 不会被压到相邻的字上。非挤压的字为 0。
  final double drawOffset;

  bool _selected = false;
  bool _isSearchResult = false;

  TextColumn({
    super.start = 0.0,
    super.end = 0.0,
    required this.charData,
    this.drawOffset = 0.0,
  });

  /// 是否选中（对应原项目 Line 25-31）
  bool get selected => _selected;
  set selected(bool value) {
    if (_selected != value) {
      textLine.invalidate();
    }
    _selected = value;
  }

  /// 是否为搜索结果（对应原项目 Line 32-43）
  bool get isSearchResult => _isSearchResult;
  set isSearchResult(bool value) {
    if (_isSearchResult != value) {
      textLine.invalidate();
      if (value) {
        textLine.searchResultColumnCount++;
      } else {
        textLine.searchResultColumnCount--;
      }
    }
    _isSearchResult = value;
  }

  /// 绘制列（对应原项目 TextColumn.draw Line 45-70）
  @override
  void draw(dynamic view, dynamic canvas) {
    if (canvas is! Canvas) return;

    // 获取画笔（对应原项目 Line 46-50）
    final textPainter = textLine.isTitle
        ? ChapterProvider.titlePaint
        : ChapterProvider.contentPaint;

    if (textPainter == null) return;

    // 获取文字颜色（对应原项目 Line 51-55）
    // 如果是朗读模式或搜索结果，使用强调色；否则使用普通文字颜色
    final int textColor;
    if (textLine.isReadAloud || isSearchResult) {
      // 对应原项目 ThemeStore.accentColor
      textColor = ThemeConfig.getAccentColor();
    } else {
      // 对应原项目 ReadBookConfig.textColor
      textColor = ReadBookConfig().textColor;
    }

    // 计算 Y 坐标
    // Flutter 的 TextPainter.paint() 使用左上角作为偏移点，而非基线
    // canvas.translate(0, line.lineTop) 已经偏移了 lineTop
    // fontMetrics.ascent = -flutterAscent（正值），flutterAscent 是负值
    // 文本顶部 = 基线 + flutterAscent = lineBase + flutterAscent
    // 相对 lineTop: y = (lineBase - lineTop) + flutterAscent = (lineBase - lineTop) - fontMetrics.ascent
    // 但 preferredLineHeight ≈ -flutterAscent + flutterDescent
    // 所以 (lineBase - lineTop) = textHeight - descent = preferredLineHeight - descent
    // y = preferredLineHeight - descent - ascent ≈ 0
    // 实际使用 +ascent 是因为 lineBase 计算中 descent 的处理方式
    final fontMetrics = textLine.isTitle
        ? ChapterProvider.titlePaintFontMetrics
        : ChapterProvider.contentPaintFontMetrics;
    final y =
        (textLine.lineBase - textLine.lineTop) + (fontMetrics?.ascent ?? 0);

    // 创建 TextSpan 并绘制
    // letterSpacing 必须与排版测量时一致，否则字符位置会偏移
    final letterSpacing = ReadBookConfig.shareConfig?.letterSpacing ?? 0.1;
    final span = TextSpan(
      text: charData,
      style: TextStyle(
        fontSize: textPainter.text?.style?.fontSize ?? 16.0,
        fontWeight: textPainter.text?.style?.fontWeight,
        color: Color(textColor),
        letterSpacing: letterSpacing,
      ),
    );

    final painter = TextPainter(text: span, textDirection: TextDirection.ltr);
    painter.layout();
    // 挤压过的标点按裁剪方向内移：列起点不变，字形平移 drawOffset
    // （之前只传了 start，drawOffset 从未生效，字形内移等于白做）
    painter.paint(canvas, Offset(start + drawOffset, y));

    // 如果选中，绘制背景矩形（对应原项目 Line 67-69）
    // 使用 PaintPool.selectedPaint 复用 Paint 对象，避免每个选中字符每次 draw 创建新 Paint
    if (_selected) {
      canvas.drawRect(
        Rect.fromLTWH(start, y, end - start, textLine.height),
        PaintPool.selectedPaint,
      );
    }
  }
}
