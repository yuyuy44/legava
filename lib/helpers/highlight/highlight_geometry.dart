/// 高亮绘制的几何计算
///
/// 对应原项目: help/HighlightGeometry.kt
///
/// 纯数学，不做任何测量或绘制——只把「基线 / 字号 / 行高」换算成填充带、
/// 波浪线采样点、删除线位置等。可独立单测，这正是把它单独拆出来的原因。
library;

import 'dart:math' as math;

import 'highlight_style.dart'; // HighlightFillShape, HighlightUnderlineKind

/// 纵向区间（对应原项目 HighlightGeometry.Band）
class HighlightBand {
  const HighlightBand(this.top, this.bottom);

  final double top;
  final double bottom;

  double get height => bottom - top;
}

/// 高亮几何计算（对应原项目 object HighlightGeometry）
class HighlightGeometry {
  const HighlightGeometry._();

  /// 字形盒中心相对基线的偏移比（对应原项目 GLYPH_BOX_CENTER_RATIO）
  ///
  /// 用于「只有高度、没有排版度量」的场景（如填充预览）反推基线位置：
  /// `baseline = height / 2 + glyphBoxCenterRatio * textSize`。
  static const double glyphBoxCenterRatio = 0.37;

  /// 保持胶囊弧度所需的最小墨迹到边缘距离（对应上游 pillClearance）
  ///
  /// 字形越靠近填充带上下边界，为保住圆角就必须留出越多横向空间。
  static double pillClearance(
    double radius,
    double inkTop,
    double inkBottom,
    double top,
    double bottom,
    double border,
  ) {
    final radiusY = (bottom - top) / 2 - border;
    if (radiusY <= 0) return math.max(radius, border + 0.01);
    final centerY = (top + bottom) / 2;
    final vertical =
        (math.max((inkTop - centerY).abs(), (inkBottom - centerY).abs()) /
                radiusY)
            .clamp(0.0, 1.0);
    final intrusion = 1 - math.sqrt(1 - vertical * vertical);
    return border + math.max(radius - border, 0) * (1 - intrusion) + 0.01;
  }

  /// 胶囊端头半径（对应原项目 pillRadiusX）
  ///
  /// 求「内椭圆仍能包住字形墨迹」的最大端头半径：字形越靠上/靠下（越接近
  /// 填充带的上下边界），可被切掉的圆角就越少，否则会把字削掉一角。
  static double pillRadiusX(
    double desired,
    double clearance,
    double inkTop,
    double inkBottom,
    double top,
    double bottom,
    double border,
  ) {
    // 墨迹已经贴到边框：既放不下边框也放不下圆角
    if (clearance <= border) return 0;
    final radiusY = (bottom - top) / 2 - border;
    if (radiusY <= 0) return 0;
    final centerY = (top + bottom) / 2;
    final vertical =
        math.max((inkTop - centerY).abs(), (inkBottom - centerY).abs()) /
        radiusY;
    final clamped = vertical.clamp(0.0, 1.0);
    final intrusion = 1 - math.sqrt(1 - clamped * clamped);
    if (intrusion == 0) return desired;
    return math
        .min(desired, border + (clearance - border) / intrusion)
        .clamp(0.0, double.infinity);
  }

  /// 填充带的上下边界（对应原项目 fillBand）
  ///
  /// 不同填充形状覆盖的纵向范围不同：矩形铺满整行，马克笔只铺字身，
  /// 底衬只占基线下方一条。结果会被收敛到 [0, height]。
  static HighlightBand fillBand(
    double baseline,
    double textSize,
    double height,
    HighlightFillShape shape,
    double dp,
  ) {
    final double top;
    final double bottom;
    switch (shape) {
      case HighlightFillShape.rectangle:
        top = 0;
        bottom = height;
        break;
      case HighlightFillShape.half:
        top = baseline - textSize * 0.5;
        bottom = baseline + 2 * dp;
        break;
      case HighlightFillShape.baseline:
        top = baseline + dp;
        bottom = baseline + 5 * dp;
        break;
      case HighlightFillShape.rounded:
      case HighlightFillShape.marker:
      case HighlightFillShape.pill:
        top = baseline - textSize * 0.9 - 2 * dp;
        bottom = baseline + textSize * 0.16 + 2 * dp;
        break;
    }
    final clampedTop = top.clamp(0.0, height);
    return HighlightBand(clampedTop, bottom.clamp(clampedTop, height));
  }

  /// 删除线的 Y（对应原项目 strikeY）：取 ascent 与 descent 的中点
  static double strikeY(double baseline, double ascent, double descent) =>
      baseline + (ascent + descent) / 2;

  /// 下划线占据的最低点（对应原项目 underlineRenderBottom）
  ///
  /// 不同线型的"视觉厚度"不同：波浪按 1.5 倍振幅算，双线要留出两条的间距。
  /// 行高计算要用它，否则下划线会被下一行压住。
  static double underlineRenderBottom(
    double baseline,
    double distancePx,
    double strokeWidthPx,
    HighlightUnderlineKind kind,
  ) {
    final width = strokeWidthPx < 0 ? 0.0 : strokeWidthPx;
    final distance = distancePx < 0 ? 0.0 : distancePx;
    final extent = switch (kind) {
      HighlightUnderlineKind.double => width + 1,
      HighlightUnderlineKind.wavy => width * 1.5,
      _ => width / 2,
    };
    return baseline + distance + extent;
  }

  /// 字形上边界（对应原项目 glyphTop）
  static double glyphTop(double baseline, double ascent, double height) =>
      (baseline + ascent).clamp(0.0, height);

  /// 字形下边界（对应原项目 glyphBottom）
  static double glyphBottom(double baseline, double descent, double height) =>
      (baseline + descent).clamp(0.0, height);

  /// 波浪线采样点（对应原项目 wavePoints）
  ///
  /// 返回扁平的 [x0,y0, x1,y1, ...]，供 Canvas 连成折线。
  static List<double> wavePoints(
    double x0,
    double x1,
    double baseY,
    double amplitude,
    double wavelength,
    double step,
  ) {
    if (x1 <= x0 || step <= 0 || wavelength <= 0) return const <double>[];
    final segments = ((x1 - x0) / step).ceil();
    final points = <double>[];
    for (var index = 0; index <= segments; index++) {
      final x = index == segments ? x1 : x0 + index * step;
      final phase = (x - x0) / wavelength * (2 * math.pi);
      points.add(x);
      points.add(baseY + amplitude * math.sin(phase));
    }
    return points;
  }
}
