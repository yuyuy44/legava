import 'dart:ui';

import 'package:flutter/widgets.dart';

import 'base_column.dart';
import '../text_line.dart';

/// 评论按钮列 - 对应原 Android 项目的 ReviewColumn.kt
///
/// 用于在文本行末尾显示评论数量的气泡按钮
class ReviewColumn extends BaseColumn {
  /// 评论数量
  final int count;

  @override
  TextLine textLine = TextLine.emptyTextLine;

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

  /// 绘制到 Canvas（对应原项目 Line 41-62）
  void drawToCanvas(Canvas canvas, double baseLine, double height) {
    if (count == 0) return;

    path.reset();
    path.moveTo(start + 1, baseLine - height * 2 / 5);
    path.lineTo(start + height / 6, baseLine - height * 0.55);
    path.lineTo(start + height / 6, baseLine - height * 0.8);
    path.lineTo(end - 1, baseLine - height * 0.8);
    path.lineTo(end - 1, baseLine);
    path.lineTo(start + height / 6, baseLine);
    path.lineTo(start + height / 6, baseLine - height / 4);
    path.close();

    // 获取评论画笔（需要从 ChapterProvider 获取 Paint 对象）
    // 注意：Flutter 中需要分别使用 Paint 和 TextPainter
    final reviewPaint = Paint()
      ..color =
          const Color(0xFF666666) // 默认灰色
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    // 绘制边框
    canvas.drawPath(path, reviewPaint);

    // 绘制文本（使用 TextPainter）
    final textPainter = TextPainter(
      text: TextSpan(
        text: countText,
        style: TextStyle(
          color: const Color(0xFF666666),
          fontSize: height * 0.5,
        ),
      ),
      textDirection: TextDirection.ltr,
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
