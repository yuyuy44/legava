/// 可组合的正文高亮样式（对应原项目 HighlightStyle.kt）
///
/// 颜色值为 ARGB，0 或 null 表示对应通道关闭。
library;

/// 填充形状
enum HighlightFillShape { rectangle, rounded, marker, half, baseline, pill }

/// 下划线线型
enum HighlightUnderlineKind { solid, wavy, dashed, dotted, double }

/// 下划线（对应原项目 HighlightStyle.Underline）
class HighlightUnderline {
  final HighlightUnderlineKind kind;
  final int color;
  final double width;
  final double distance;

  const HighlightUnderline({
    this.kind = HighlightUnderlineKind.solid,
    this.color = 0,
    this.width = defaultWidth,
    this.distance = defaultDistance,
  });

  static const defaultWidth = 1.0;
  static const minWidth = 0.0;
  static const maxWidth = 10.0;
  static const defaultDistance = 0.0;
  static const minDistance = 0.0;
  static const maxDistance = 30.0;

  HighlightUnderline normalized() {
    final w = width.isFinite ? width.clamp(minWidth, maxWidth).toDouble() : defaultWidth;
    final d = distance.isFinite
        ? distance.clamp(minDistance, maxDistance).toDouble()
        : defaultDistance;
    if (w == width && d == distance) return this;
    return HighlightUnderline(kind: kind, color: color, width: w, distance: d);
  }
}

/// 单色装饰（删除线/边框/着重号）
class HighlightDeco {
  final int color;
  const HighlightDeco({this.color = 0});
}

/// 阴影（对应原项目 HighlightStyle.Shadow）
class HighlightShadow {
  final double radius;
  final double dx;
  final double dy;
  final int color;

  const HighlightShadow({
    this.radius = 3,
    this.dx = 2,
    this.dy = 2,
    this.color = 0x80000000,
  });

  HighlightShadow normalized() {
    final r = radius.isFinite ? radius.clamp(0.0, 10.0).toDouble() : 0.0;
    final x = dx.isFinite ? dx.clamp(-10.0, 10.0).toDouble() : 0.0;
    final y = dy.isFinite ? dy.clamp(-10.0, 10.0).toDouble() : 0.0;
    if (r == radius && x == dx && y == dy) return this;
    return HighlightShadow(radius: r, dx: x, dy: y, color: color);
  }
}

/// 正文高亮样式
class HighlightStyle {
  final int fill;
  final HighlightFillShape? fillShape;
  final int textColor;
  final bool bold;
  final bool italic;
  final HighlightUnderline? underline;
  final HighlightDeco? strike;
  final HighlightDeco? box;
  final HighlightDeco? emphasis;
  final HighlightShadow? shadow;
  final String fontPath;
  final double? pillPaddingScale;
  final double? fontSize;
  final double? letterSpacing;

  const HighlightStyle({
    this.fill = 0,
    this.fillShape,
    this.textColor = 0,
    this.bold = false,
    this.italic = false,
    this.underline,
    this.strike,
    this.box,
    this.emphasis,
    this.shadow,
    this.fontPath = '',
    this.pillPaddingScale,
    this.fontSize,
    this.letterSpacing,
  });

  HighlightFillShape get resolvedFillShape => fillShape ?? HighlightFillShape.rectangle;

  String get resolvedFontPath => fontPath;

  double get resolvedPillPaddingScale =>
      pillPaddingScale != null && pillPaddingScale!.isFinite
          ? pillPaddingScale!.clamp(0.25, 2.0).toDouble()
          : 1.0;

  double? get resolvedFontSize =>
      fontSize != null && fontSize!.isFinite ? fontSize!.clamp(5.0, 100.0).toDouble() : null;

  double? get resolvedLetterSpacing => letterSpacing != null && letterSpacing!.isFinite
      ? letterSpacing!.clamp(-0.5, 1.0).toDouble()
      : null;

  /// 改变了字形度量，排版需重新计算
  bool get changesTextMetrics =>
      resolvedFontSize != null || resolvedLetterSpacing != null;

  bool get isEmpty =>
      fill == 0 &&
      textColor == 0 &&
      !bold &&
      !italic &&
      underline == null &&
      strike == null &&
      box == null &&
      emphasis == null &&
      shadow == null &&
      resolvedFontPath.isEmpty &&
      !changesTextMetrics;

  /// 需要逐列绘制（仅填充可在整行层面绘制）
  bool get needsPerColumnDraw =>
      textColor != 0 ||
      bold ||
      italic ||
      underline != null ||
      strike != null ||
      box != null ||
      emphasis != null ||
      shadow != null ||
      resolvedFontPath.isNotEmpty ||
      changesTextMetrics;

  HighlightStyle copyWith({
    int? fill,
    HighlightFillShape? fillShape,
    int? textColor,
    bool? bold,
    bool? italic,
    HighlightUnderline? underline,
    HighlightDeco? strike,
    HighlightDeco? box,
    HighlightDeco? emphasis,
    HighlightShadow? shadow,
    String? fontPath,
    double? pillPaddingScale,
    double? fontSize,
    double? letterSpacing,
  }) =>
      HighlightStyle(
        fill: fill ?? this.fill,
        fillShape: fillShape ?? this.fillShape,
        textColor: textColor ?? this.textColor,
        bold: bold ?? this.bold,
        italic: italic ?? this.italic,
        underline: underline ?? this.underline,
        strike: strike ?? this.strike,
        box: box ?? this.box,
        emphasis: emphasis ?? this.emphasis,
        shadow: shadow ?? this.shadow,
        fontPath: fontPath ?? this.fontPath,
        pillPaddingScale: pillPaddingScale ?? this.pillPaddingScale,
        fontSize: fontSize ?? this.fontSize,
        letterSpacing: letterSpacing ?? this.letterSpacing,
      );

  HighlightStyle normalized() {
    final u = underline?.normalized();
    final s = shadow?.normalized();
    final padding = pillPaddingScale == null ? null : resolvedPillPaddingScale;
    return copyWith(
      underline: u,
      shadow: s,
      pillPaddingScale: padding,
      fontSize: resolvedFontSize,
      letterSpacing: resolvedLetterSpacing,
    );
  }

  /// 以 other 覆盖 base 的非零通道（对应原项目 HighlightStyle.merge）
  static HighlightStyle merge(HighlightStyle? base, HighlightStyle other) {
    final current = base ?? const HighlightStyle();
    return current.copyWith(
      fill: other.fill != 0 ? other.fill : current.fill,
      fillShape: other.fill != 0 ? other.fillShape : current.fillShape,
      pillPaddingScale:
          other.fill != 0 ? other.pillPaddingScale : current.pillPaddingScale,
      textColor: other.textColor != 0 ? other.textColor : current.textColor,
      bold: other.bold || current.bold,
      italic: other.italic || current.italic,
      underline: other.underline ?? current.underline,
      strike: other.strike ?? current.strike,
      box: other.box ?? current.box,
      emphasis: other.emphasis ?? current.emphasis,
      shadow: other.shadow ?? current.shadow,
      fontPath: other.resolvedFontPath.isNotEmpty
          ? other.resolvedFontPath
          : current.resolvedFontPath,
      fontSize: other.resolvedFontSize ?? current.resolvedFontSize,
      letterSpacing: other.resolvedLetterSpacing ?? current.resolvedLetterSpacing,
    );
  }
}
