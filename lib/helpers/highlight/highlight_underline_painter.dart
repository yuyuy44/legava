import 'dart:ui' as ui;

import 'package:legava/helpers/highlight/highlight_geometry.dart';
import 'package:legava/helpers/highlight/highlight_style.dart';

/// 下划线的线型绘制（对应原项目 HighlightDraw 里按 Kind 分支的画法）
///
/// 与 [HighlightFillPainter] 同样从 TextLine 里提取出来，让**正文渲染**与
/// **样式预览**共用同一份代码 —— 预览若另写一套，波浪线的采样、双线的居中、
/// 虚线步进迟早会和书里长得不一样。
///
/// 这里只负责"从 left 到 right、中心在 y 画一条某种线型的线"，
/// 纵向定位（y 怎么算）由调用方各自主导。
class HighlightUnderlinePainter {
  const HighlightUnderlinePainter._();

  /// 画一段下划线
  ///
  /// [amplitude] 波浪振幅，由调用方算好传入（正文用
  /// ChapterProvider.underlineAmplitudeOf）。不在这里调用是为了避免 painter
  /// 反向依赖 ChapterProvider 造成循环引用。
  static void drawKind(
    ui.Canvas canvas,
    ui.Paint paint, {
    required double left,
    required double right,
    required double y,
    required HighlightUnderline underline,
    required double density,
    required double amplitude,
  }) {
    switch (underline.kind) {
      case HighlightUnderlineKind.solid:
        canvas.drawLine(ui.Offset(left, y), ui.Offset(right, y), paint);
        break;

      case HighlightUnderlineKind.double:
        // 对应原项目：separation = width + 1dp，两条线画在 y ± separation/2
        // —— **以 y 为中心**，不是从 y 往下排两条。
        final separation = paint.strokeWidth + density;
        canvas.drawLine(
          ui.Offset(left, y - separation / 2),
          ui.Offset(right, y - separation / 2),
          paint,
        );
        canvas.drawLine(
          ui.Offset(left, y + separation / 2),
          ui.Offset(right, y + separation / 2),
          paint,
        );
        break;

      case HighlightUnderlineKind.dashed:
        // 对应原项目：dashLength = 6dp，step = dashLength + 4dp
        final dash = 6.0 * density;
        final step = dash + 4.0 * density;
        var x = left;
        while (x < right) {
          final stop = x + dash > right ? right : x + dash;
          canvas.drawLine(ui.Offset(x, y), ui.Offset(stop, y), paint);
          x += step;
        }
        break;

      case HighlightUnderlineKind.dotted:
        // 对应原项目：画**圆点**（fillPaint），半径 = width/2，步进 3.5dp，
        // 圆心从 x0 + radius 开始。不是画短线段。
        final radius = paint.strokeWidth / 2;
        final dotPaint = ui.Paint()
          ..color = paint.color
          ..style = ui.PaintingStyle.fill;
        var center = left + radius;
        while (center <= right) {
          canvas.drawCircle(ui.Offset(center, y), radius, dotPaint);
          center += 3.5 * density;
        }
        break;

      case HighlightUnderlineKind.doubleDashed:
        // 双虚线：间距同 double（width + 1dp），每条按 dashed 步进采样
        final sep = paint.strokeWidth + density;
        final d = 6.0 * density;
        final st = d + 4.0 * density;
        for (final dy in [-sep / 2, sep / 2]) {
          var x = left;
          while (x < right) {
            final stop = x + d > right ? right : x + d;
            canvas.drawLine(
              ui.Offset(x, y + dy),
              ui.Offset(stop, y + dy),
              paint,
            );
            x += st;
          }
        }
        break;

      case HighlightUnderlineKind.wavy:
        // 采样步长取波长的 1/8：原来是 1/3（一个周期只 3 个点），画出来是折
        // 线，再被粗描边一糊就成了「实线 + 波浪」的观感；而且命中很短时只有
        // 2 个点，直接退化成一条直线。
        final wavelength = 6 * density;
        final points = HighlightGeometry.wavePoints(
          left,
          right,
          y,
          amplitude,
          wavelength,
          wavelength / 8,
        );
        if (points.length < 4) break;
        final path = ui.Path()..moveTo(points[0], points[1]);
        for (var i = 2; i + 1 < points.length; i += 2) {
          path.lineTo(points[i], points[i + 1]);
        }
        canvas.drawPath(path, paint);
        break;
    }
  }
}
