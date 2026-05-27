import 'package:flutter/material.dart'; // Colors, Canvas, Paint
import 'package:legado_flutter/helpers/config/read_book_config.dart'; // ReadBookConfig
import 'package:legado_flutter/helpers/config/theme_config.dart'; // ThemeConfig
import 'package:legado_flutter/ui/book/read/page/provider/chapter_provider.dart'; // ChapterProvider
import 'base_column.dart';

/// 文本列实体 - 对应原 Android 项目的 TextColumn.kt
class TextColumn extends BaseColumn {
  final String charData;
  bool _selected = false;
  bool _isSearchResult = false;

  TextColumn({super.start = 0.0, super.end = 0.0, required this.charData});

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
      textColor = ThemeConfig().accentColor;
    } else {
      // 对应原项目 ReadBookConfig.textColor
      textColor = ReadBookConfig().textColor;
    }

    // 计算 Y 坐标
    // Flutter 的 TextPainter.paint() 使用左上角作为偏移点，而非基线
    // 需要从基线位置减去 ascent（ascent 在 FontMetrics 中为负值，所以用 +）
    final fontMetrics = textLine.isTitle
        ? ChapterProvider.titlePaintFontMetrics
        : ChapterProvider.contentPaintFontMetrics;
    final y = (textLine.lineBase - textLine.lineTop) + (fontMetrics?.ascent ?? 0);

    // 创建 TextSpan 并绘制（Flutter 优化：使用 TextPainter）
    final span = TextSpan(
      text: charData,
      style: TextStyle(
        fontSize: textPainter.text?.style?.fontSize ?? 16.0,
        color: Color(textColor),
      ),
    );

    final painter = TextPainter(text: span, textDirection: TextDirection.ltr);
    painter.layout();
    painter.paint(canvas, Offset(start, y));

    // 如果选中，绘制背景矩形（对应原项目 Line 67-69）
    if (_selected) {
      // 从 view 获取 selectedPaint（view 应该是 ContentTextView）
      Paint? selectedPaint;
      if (view != null && view is Object) {
        try {
          // 尝试通过反射获取 selectedPaint 字段
          // 注意：Dart 不支持直接反射访问私有字段，这里简化处理
          selectedPaint = Paint()
            ..color = Colors.blue.withValues(alpha: 0.3)
            ..style = PaintingStyle.fill;
        } catch (e) {
          // 如果失败，使用默认画笔
          selectedPaint = Paint()
            ..color = Colors.blue.withValues(alpha: 0.3)
            ..style = PaintingStyle.fill;
        }
      } else {
        selectedPaint = Paint()
          ..color = Colors.blue.withValues(alpha: 0.3)
          ..style = PaintingStyle.fill;
      }

      canvas.drawRect(
        Rect.fromLTWH(start, y, end - start, textLine.height),
        selectedPaint,
      );
    }
  }
}
