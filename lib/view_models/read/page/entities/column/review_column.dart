import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'package:legava/view_models/read/page/entities/column/base_column.dart';
import 'package:legava/helpers/paint_pool.dart';
import 'package:legava/view_models/read/page/provider/chapter_provider.dart';
import 'package:legava/helpers/config/read_book_config.dart';
import 'package:legava/helpers/read/review_icon_loader.dart';

/// 评论按钮列 - 对应原 Android 项目的 ReviewColumn.kt
///
/// 用于在文本行末尾显示评论数量的气泡按钮
class ReviewColumn extends BaseColumn {
  /// 评论数量
  final int count;

  ReviewColumn({super.start = 0.0, super.end = 0.0, this.count = 0});

  /// 评论数量文本（超过 999 显示 999）
  String get countText {
    if (count > 999) {
      return "999";
    }
    return count.toString();
  }

  /// 绘制路径（懒加载）
  Path? _path;
  Path get path {
    _path ??= Path();
    return _path!;
  }

  /// 绘制列（对应原项目 ReviewColumn.draw Line 23-30）
  ///
  /// 根据文本行类型（标题/正文）选择对应的画笔，并调用 drawToCanvas
  @override
  void draw(dynamic view, dynamic canvas) {
    if (canvas is! Canvas) return;

    // 获取画笔（对应原项目 Line 24-28）
    final textPainter = textLine.isTitle
        ? ChapterProvider.titlePaint
        : ChapterProvider.contentPaint;

    if (textPainter == null) return;

    // 调用 drawToCanvas（对应原项目 Line 29）
    drawToCanvas(
      canvas,
      textLine.lineBase,
      textPainter.text?.style?.fontSize ?? 16.0,
    );
  }

  /// 绘制到 Canvas（对应原项目 Line 41-62）
  void drawToCanvas(Canvas canvas, double baseLine, double height) {
    if (count == 0) return;

    // 上游 ReviewColumn.drawToCanvas：优先画自定义 SVG 图标
    // （ChapterProvider.getReviewIconBitmap），取不到才回落画气泡。
    final iconWidth = (end - start).round().clamp(1, 4096);
    final iconHeight = (height * 0.9).round().clamp(1, 4096);
    final ui.Image? icon = ReviewIconLoader.cached(
      count,
      iconWidth,
      iconHeight,
    );
    if (icon != null) {
      final drawHeight = math.min(
        height * 0.9,
        (end - start) * icon.height / icon.width,
      );
      canvas.drawImageRect(
        icon,
        Rect.fromLTWH(0, 0, icon.width.toDouble(), icon.height.toDouble()),
        Rect.fromLTWH(start, baseLine - drawHeight, end - start, drawHeight),
        PaintPool.imagePaint,
      );
      return;
    }

    path.reset();
    path.moveTo(start + 1, baseLine - height * 2 / 5);
    path.lineTo(start + height / 6, baseLine - height * 0.55);
    path.lineTo(start + height / 6, baseLine - height * 0.8);
    path.lineTo(end - 1, baseLine - height * 0.8);
    path.lineTo(end - 1, baseLine);
    path.lineTo(start + height / 6, baseLine);
    path.lineTo(start + height / 6, baseLine - height / 4);
    path.close();

    // 从 ChapterProvider 获取 reviewPaint（对应原项目 Line 52: val reviewPaint = ChapterProvider.reviewPaint）
    // 原项目 reviewPaint 是 TextPaint，同时用作 Paint（绘制路径边框）和 TextPaint（绘制文本）
    // Flutter 中 TextPainter 仅用于文本，因此颜色统一从 reviewPaint 的样式获取，
    // 路径绘制使用普通 Paint 并复用相同颜色，以保持与原项目主题色一致
    final reviewPaint = ChapterProvider.reviewPaint;
    // reviewPaint 在 ChapterProvider 中已创建（textAlign: center），但未设置 text/style
    // 上游 reviewPaint.color = reviewIconColor.takeIf { != 0 } ?: contentPaint.color
    final config = ReadBookConfig();
    final textColor = Color(
      config.reviewIconColor != 0 ? config.reviewIconColor : config.textColor,
    );

    // 绘制边框（对应原项目 reviewPaint.style = Paint.Style.STROKE; canvas.drawPath）
    // 使用 PaintPool.reviewBorderPaint 缓存 Paint，仅更新 color 属性
    PaintPool.reviewBorderPaint.color = textColor;
    canvas.drawPath(path, PaintPool.reviewBorderPaint);

    // 绘制文本（对应原项目 reviewPaint.style = Paint.Style.FILL; canvas.drawText）
    // 复用 ChapterProvider.reviewPaint 以保持与原项目画笔管理一致
    final textPainter =
        reviewPaint ?? TextPainter(textDirection: TextDirection.ltr);
    textPainter.text = TextSpan(
      text: countText,
      style: TextStyle(color: textColor, fontSize: height * 0.5),
    );
    textPainter.layout();
    textPainter.paint(
      canvas,
      Offset(
        (start + height / 9 + end) / 2 - textPainter.width / 2,
        baseLine - height * 0.23 - textPainter.height / 2,
      ),
    );
  }
}
