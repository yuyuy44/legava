import 'dart:ui' as ui;

/// 装饰绘制：方框与着重号（对应原项目 HighlightDraw 的 box / emphasis 部分）
///
/// 与 [HighlightFillPainter]、[HighlightUnderlinePainter] 同样从 TextLine 里
/// 提取出来，让**正文渲染**与**样式预览**共用同一份代码 —— 线宽、圆点半径、
/// 内缩量若两处各写一份，迟早会长得不一样。
///
/// 几何（上下边界、圆心 x）由调用方算好传入，这里只负责形状本身。
class HighlightDecoPainter {
  const HighlightDecoPainter._();

  /// 方框（对应原项目 drawRun 的 box 部分）
  ///
  /// 1.5dp 描边矩形，描边内缩半个线宽以保证整条线落在边界内。
  static void drawBox(
    ui.Canvas canvas, {
    required double left,
    required double right,
    required double top,
    required double bottom,
    required int color,
    required double density,
  }) {
    final stroke = 1.5 * density;
    final paint = ui.Paint()
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = ui.Color(color);
    // 内缩半个线宽，保证描边整条落在矩形边界内（不被裁一半）
    final inset = stroke / 2;
    final l = left + inset;
    final r = right - inset;
    final t = top + inset;
    final b = bottom - inset;
    if (r <= l || b <= t) return;
    canvas.drawRect(ui.Rect.fromLTRB(l, t, r, b), paint);
  }

  /// 着重号（对应原项目 drawEmphasis）
  ///
  /// 上游是**逐字**一个点，画在行底部（y = height - radius - 0.5dp）。
  /// [centers] 是每个字的横向中心；[cy] 与 [radius] 由调用方算好。
  static void drawEmphasis(
    ui.Canvas canvas, {
    required List<double> centers,
    required double cy,
    required double radius,
    required int color,
  }) {
    final paint = ui.Paint()
      ..style = ui.PaintingStyle.fill
      ..color = ui.Color(color);
    for (final cx in centers) {
      canvas.drawCircle(ui.Offset(cx, cy), radius, paint);
    }
  }
}
