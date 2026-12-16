import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:legava/helpers/highlight/highlight_geometry.dart';
import 'package:legava/helpers/highlight/highlight_style.dart';

/// 高亮填充的绘制（对应原项目 HighlightDraw.drawFillRun + FillShape.PILL）
///
/// 从 TextLine 里提取出来，是为了让**正文渲染**与**样式预览**（规则编辑对话框
/// 的填充预览）复用同一份代码。
///
/// 这很重要：预览若另写一套，形状 / 渐变 / 胶囊描边迟早会和实际渲染漂移。
/// 本项目已经在「排版预留 vs 绘制位置」「波浪振幅 vs 预留」上踩过两次这种
/// 「两处各算一套」的坑，预览不该成为第三处。
///
/// 所有几何都由调用方算好传入（[top]/[bottom] 来自 HighlightGeometry.fillBand），
/// 这里只负责**形状本身**，不关心行/页坐标系。
class HighlightFillPainter {
  const HighlightFillPainter._();

  /// 非文本列（图片等）：胶囊外扩后要避开，避免盖住图片边缘
  static void drawFillRun(
    ui.Canvas canvas,
    ui.Paint paint, {
    required double left,
    required double right,
    required double top,
    required double bottom,
    required int fill,
    required HighlightFillShape shape,
    required double pillPaddingScale,
    double? horizontalPadding,
    required double density,
    required double inkTop,
    required double inkBottom,
    required List<double> charLefts,
    required List<double> charRights,
    List<({double start, double end})> nonTextColumns = const [],
  }) {
    final radiusY = (bottom - top) / 2;
    final pillPadding = radiusY * pillPaddingScale;
    final requested = horizontalPadding == null
        ? null
        : horizontalPadding * density;

    // 显式左右边距按字形/字盒范围计算，对所有填充形状统一生效；
    // null 时完全保留旧版按 pillPaddingScale 外扩的行为。
    var fillLeft = left;
    var fillRight = right;
    if (requested != null && charLefts.isNotEmpty && charRights.isNotEmpty) {
      final inkLeft = charLefts.reduce(math.min);
      final inkRight = charRights.reduce(math.max);
      var clearance = requested;
      if (shape == HighlightFillShape.pill) {
        clearance = math.max(clearance, pillPadding - (inkRight - inkLeft) / 2);
        clearance = math.max(
          clearance,
          HighlightGeometry.pillClearance(
            pillPadding,
            inkTop,
            inkBottom,
            top,
            bottom,
            1 * density,
          ),
        );
      }
      fillLeft = math.min(left, inkLeft - clearance);
      fillRight = math.max(right, inkRight + clearance);
      if (shape == HighlightFillShape.pill) {
        final extra =
            (pillPadding * 2 - (fillRight - fillLeft)).clamp(
              0.0,
              double.infinity,
            ) /
            2;
        fillLeft -= extra;
        fillRight += extra;
      }
    }

    if (shape == HighlightFillShape.pill) {
      final clamped = _avoidNonTextColumns(
        fillLeft,
        fillRight,
        left,
        right,
        nonTextColumns,
      );
      fillLeft = clamped.$1;
      fillRight = clamped.$2;
    }

    final rect = ui.Rect.fromLTRB(fillLeft, top, fillRight, bottom);

    switch (shape) {
      case HighlightFillShape.rectangle:
      case HighlightFillShape.half:
      case HighlightFillShape.baseline:
        paint
          ..shader = null
          ..color = ui.Color(fill);
        canvas.drawRect(rect, paint);
        break;

      case HighlightFillShape.rounded:
        paint
          ..shader = null
          ..color = ui.Color(fill);
        canvas.drawRRect(
          ui.RRect.fromRectAndRadius(rect, ui.Radius.circular(3 * density)),
          paint,
        );
        break;

      case HighlightFillShape.marker:
        // 对应原项目：LinearGradient 两端取「去掉 alpha 的同色」做透明收尾，
        // 让马克笔笔迹两端渐隐而不是硬切。
        paint
          ..color = ui.Color(fill)
          ..shader = ui.Gradient.linear(
            ui.Offset(rect.left, 0),
            ui.Offset(rect.right, 0),
            <ui.Color>[
              ui.Color(fill & 0x00FFFFFF),
              ui.Color(fill),
              ui.Color(fill),
              ui.Color(fill & 0x00FFFFFF),
            ],
            const <double>[0.0, 0.04, 0.96, 1.0],
          );
        final unit = 2 * density;
        canvas.drawRRect(
          ui.RRect.fromRectAndCorners(
            rect,
            topLeft: ui.Radius.elliptical(unit, unit * 2),
            topRight: ui.Radius.elliptical(unit * 2.5, unit),
            bottomRight: ui.Radius.elliptical(unit * 1.5, unit * 2),
            bottomLeft: ui.Radius.elliptical(unit * 2, unit),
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
          density: density,
          inkTop: inkTop,
          inkBottom: inkBottom,
          charLefts: charLefts,
          charRights: charRights,
        );
        break;
    }
  }

  /// 胶囊填充（对应原项目 FillShape.PILL）
  ///
  /// 主体是半透明（alpha × 0.35）的胶囊，再叠一圈 1dp 的同色描边。描边用
  /// **even-odd 的双路径**（外轮廓 + 内缩一圈的轮廓）填出来，而不是给胶囊
  /// 描边——后者在横向压扁时线宽会探到墨迹里。
  static void _drawPill(
    ui.Canvas canvas,
    ui.Paint paint, {
    required ui.Rect rect,
    required int fill,
    required double paddingScale,
    required double density,
    required double inkTop,
    required double inkBottom,
    required List<double> charLefts,
    required List<double> charRights,
  }) {
    final radiusY = rect.height / 2;
    final padding = radiusY * paddingScale;
    final border = 1 * density;

    // 显式边距已经在 drawFillRun 统一算好；这里只保留旧版 pillPaddingScale
    // 的外扩，避免两种情况叠加。
    var left = rect.left;
    var right = rect.right;
    if (charLefts.isEmpty || charRights.isEmpty) {
      left -= padding;
      right += padding;
    }

    // 2) 墨迹感知的端头半径（对应原项目 Line 537-562）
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
      _pillRRect(
        left,
        rect.top,
        right,
        rect.bottom,
        leftRadius,
        rightRadius,
        radiusY,
      ),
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
      path.addRRect(
        _pillRRect(
          left,
          rect.top,
          right,
          rect.bottom,
          leftRadius,
          rightRadius,
          radiusY,
        ),
      );
      path.addRRect(
        _pillRRect(
          left + border,
          rect.top + border,
          right - border,
          rect.bottom - border,
          innerLeft,
          innerRight,
          innerRadiusY,
        ),
      );
      paint.color = ui.Color(fill);
      canvas.drawPath(path, paint);
    }
  }

  /// 把胶囊的左右边界从非文本列（图片）上挪开
  ///
  /// 对应原项目 TextLine.drawHighlightFills Line 519-536：外扩之后向前后遍历
  /// 列，遇到不是文本列的就把它挡在外面。图片列没有"字"可衬，胶囊压上去会
  /// 盖住图片边缘。
  static (double, double) _avoidNonTextColumns(
    double left,
    double right,
    double runStart,
    double runEnd,
    List<({double start, double end})> nonTextColumns,
  ) {
    var l = left;
    var r = right;
    for (final column in nonTextColumns) {
      // 只关心与外扩后区间相交的列
      if (column.end <= l || column.start >= r) continue;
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

  static ui.RRect _pillRRect(
    double left,
    double top,
    double right,
    double bottom,
    double leftRadius,
    double rightRadius,
    double radiusY,
  ) => ui.RRect.fromLTRBAndCorners(
    left,
    top,
    right,
    bottom,
    topLeft: ui.Radius.elliptical(leftRadius, radiusY),
    topRight: ui.Radius.elliptical(rightRadius, radiusY),
    bottomRight: ui.Radius.elliptical(rightRadius, radiusY),
    bottomLeft: ui.Radius.elliptical(leftRadius, radiusY),
  );

  /// 按比例缩放颜色的 alpha（对应原项目 scaleAlpha）
  static ui.Color _scaleAlpha(int color, double factor) {
    final a = ((color >> 24) & 0xFF) * factor;
    return ui.Color((color & 0x00FFFFFF) | ((a.round() & 0xFF) << 24));
  }
}
