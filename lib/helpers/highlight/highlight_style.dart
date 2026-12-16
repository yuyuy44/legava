/// 可组合的正文高亮样式
///
/// 对应原项目: help/HighlightStyle.kt
///
/// 颜色统一用 **ARGB 整数**（与 Flutter 的 [Color] 构造一致），`0` 表示该
/// 通道关闭。所有数值字段在 [normalized] 里做区间收敛，避免脏数据把绘制搞崩。
library;

/// 下划线类型（对应原项目 HighlightStyle.Kind）
enum HighlightUnderlineKind {
  solid,
  wavy,
  dashed,
  dotted,
  double,
  doubleDashed,
}

/// 填充形状（对应原项目 HighlightStyle.FillShape）
enum HighlightFillShape { rectangle, rounded, marker, half, baseline, pill }

/// 有限数收敛：null 或非有限值（NaN / Infinity）回退到默认值
double _clampFinite(double? value, double min, double max, double fallback) {
  if (value == null || !value.isFinite) return fallback;
  return value.clamp(min, max).toDouble();
}

/// 下划线（对应原项目 HighlightStyle.Underline）
class HighlightUnderline {
  const HighlightUnderline({
    this.kind = HighlightUnderlineKind.solid,
    this.color = 0,
    this.width = defaultWidth,
    this.distance = defaultDistance,
  });

  static const double defaultWidth = 1;
  static const double minWidth = 0;
  static const double maxWidth = 10;

  static const double defaultDistance = 0;
  static const double minDistance = 0;
  static const double maxDistance = 30;

  final HighlightUnderlineKind kind;
  final int color;
  final double width;
  final double distance;

  /// 收敛到合法区间；无变化时返回 this（避免无谓的新对象）
  HighlightUnderline normalized() {
    final w = _clampFinite(width, minWidth, maxWidth, defaultWidth);
    final d = _clampFinite(distance, minDistance, maxDistance, defaultDistance);
    if (w == width && d == distance) return this;
    return HighlightUnderline(kind: kind, color: color, width: w, distance: d);
  }

  HighlightUnderline copyWith({
    HighlightUnderlineKind? kind,
    int? color,
    double? width,
    double? distance,
  }) => HighlightUnderline(
    kind: kind ?? this.kind,
    color: color ?? this.color,
    width: width ?? this.width,
    distance: distance ?? this.distance,
  );

  Map<String, dynamic> toJson() => {
    'kind': kind.name,
    'color': color,
    'width': width,
    'distance': distance,
  };

  factory HighlightUnderline.fromJson(Map<String, dynamic> json) =>
      HighlightUnderline(
        kind: HighlightUnderlineKind.values.firstWhere(
          (e) => e.name == json['kind'],
          orElse: () => HighlightUnderlineKind.solid,
        ),
        color: _intOf(json['color']),
        width: _doubleOf(json['width']) ?? defaultWidth,
        distance: _doubleOf(json['distance']) ?? defaultDistance,
      );

  @override
  bool operator ==(Object other) =>
      other is HighlightUnderline &&
      other.kind == kind &&
      other.color == color &&
      other.width == width &&
      other.distance == distance;

  @override
  int get hashCode => Object.hash(kind, color, width, distance);
}

/// 单色装饰（删除线 / 方框 / 着重号，对应原项目 HighlightStyle.Deco）
class HighlightDeco {
  const HighlightDeco({this.color = 0});

  final int color;

  Map<String, dynamic> toJson() => {'color': color};

  factory HighlightDeco.fromJson(Map<String, dynamic> json) =>
      HighlightDeco(color: _intOf(json['color']));

  @override
  bool operator ==(Object other) =>
      other is HighlightDeco && other.color == color;

  @override
  int get hashCode => color.hashCode;
}

/// 阴影 / 发光（对应原项目 HighlightStyle.Shadow）
class HighlightShadow {
  const HighlightShadow({
    this.radius = 3,
    this.dx = 2,
    this.dy = 2,
    this.color = 0x80000000,
  });

  /// 默认颜色为半透明黑（ARGB）
  static const int defaultColor = 0x80000000;

  /// 取值范围与默认值（对应上游 Shadow.normalized 的 coerceIn）
  static const double minRadius = 0;
  static const double maxRadius = 10;
  static const double minOffset = -10;
  static const double maxOffset = 10;
  static const double defaultRadius = 3;
  static const double defaultDx = 2;
  static const double defaultDy = 2;

  final double radius;
  final double dx;
  final double dy;
  final int color;

  HighlightShadow normalized() {
    final r = _clampFinite(radius, 0, 10, 0);
    final x = _clampFinite(dx, -10, 10, 0);
    final y = _clampFinite(dy, -10, 10, 0);
    if (r == radius && x == dx && y == dy) return this;
    return HighlightShadow(radius: r, dx: x, dy: y, color: color);
  }

  Map<String, dynamic> toJson() => {
    'radius': radius,
    'dx': dx,
    'dy': dy,
    'color': color,
  };

  factory HighlightShadow.fromJson(Map<String, dynamic> json) =>
      HighlightShadow(
        radius: _doubleOf(json['radius']) ?? 3,
        dx: _doubleOf(json['dx']) ?? 2,
        dy: _doubleOf(json['dy']) ?? 2,
        color: _intOf(json['color'], fallback: defaultColor),
      );

  @override
  bool operator ==(Object other) =>
      other is HighlightShadow &&
      other.radius == radius &&
      other.dx == dx &&
      other.dy == dy &&
      other.color == color;

  @override
  int get hashCode => Object.hash(radius, dx, dy, color);
}

/// 正文高亮样式（对应原项目 HighlightStyle）
/// 标注预设样式（对应原项目 HighlightStyles.presets）
///
/// 手动划线**必须**有一个可见的样式：上游在 ReadBookActivity Line 1336 用
/// `visibleHighlightStyle()` 兜底为空样式的情况，否则划完什么也看不见。
/// 第一个预设即兜底值。
class HighlightStyles {
  const HighlightStyles._();

  static const List<HighlightStyle> presets = [
    // 半透明黄绿，矩形
    HighlightStyle(fill: 0x80FFF176),
    // 半透明浅蓝，圆角
    HighlightStyle(fill: 0x804FC3F7, fillShape: HighlightFillShape.rounded),
    // 半透明浅绿，半高
    HighlightStyle(fill: 0x8069F0AE, fillShape: HighlightFillShape.half),
    // 红色波浪线
    HighlightStyle(
      underline: HighlightUnderline(
        kind: HighlightUnderlineKind.wavy,
        color: 0xFFE53935,
      ),
    ),
    // 蓝色实线 + 加粗
    HighlightStyle(
      underline: HighlightUnderline(
        kind: HighlightUnderlineKind.solid,
        color: 0xFF1E88E5,
      ),
      bold: true,
    ),
    // 灰色删除线
    HighlightStyle(strike: HighlightDeco(color: 0xFF9E9E9E)),
    // 红色着重号
    HighlightStyle(emphasis: HighlightDeco(color: 0xFFE53935)),
  ];

  /// 保证样式**可见**（对应原项目 visibleHighlightStyle）
  ///
  /// 空样式或 null 都退回第一个预设。
  static HighlightStyle visible(HighlightStyle? style) =>
      (style == null || style.isEmpty) ? presets.first : style;
}

class HighlightStyle {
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
    this.horizontalPadding,
  });

  /// 背景填充色，0 = 不填充
  final int fill;
  final HighlightFillShape? fillShape;

  /// 文字颜色，0 = 不变
  final int textColor;

  final bool bold;
  final bool italic;

  final HighlightUnderline? underline;
  final HighlightDeco? strike;
  final HighlightDeco? box;
  final HighlightDeco? emphasis;
  final HighlightShadow? shadow;

  final String fontPath;

  /// 胶囊填充的内边距比例
  final double? pillPaddingScale;

  final double? fontSize;
  final double? letterSpacing;

  /// 独立左右边距（dp）；null 保持旧版按字形盒外扩的行为。
  final double? horizontalPadding;

  HighlightFillShape get resolvedFillShape =>
      fillShape ?? HighlightFillShape.rectangle;

  double get resolvedPillPaddingScale =>
      _clampFinite(pillPaddingScale, 0.25, 2, 1);

  double? get resolvedFontSize => _clampOrNull(fontSize, 5, 100);

  double? get resolvedLetterSpacing => _clampOrNull(letterSpacing, -0.5, 1);

  double? get resolvedHorizontalPadding =>
      _clampOrNull(horizontalPadding, 0, 64);

  /// 是否改变文字度量：改变了就得重新排版，不能只在上层画一笔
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
      fontPath.isEmpty &&
      !changesTextMetrics &&
      resolvedHorizontalPadding == null;

  /// 是否需要在每一列上单独绘制（而非整段一次画完）
  bool get needsPerColumnDraw =>
      textColor != 0 ||
      bold ||
      italic ||
      underline != null ||
      strike != null ||
      box != null ||
      emphasis != null ||
      shadow != null ||
      fontPath.isNotEmpty ||
      changesTextMetrics ||
      resolvedHorizontalPadding != null;

  /// 收敛各子样式；无变化时返回 this
  HighlightStyle normalized() {
    final u = underline?.normalized();
    final s = shadow?.normalized();
    final padding = pillPaddingScale == null ? null : resolvedPillPaddingScale;
    final horizontal = horizontalPadding == null
        ? null
        : resolvedHorizontalPadding;
    if (u == underline &&
        s == shadow &&
        padding == pillPaddingScale &&
        horizontal == horizontalPadding) {
      return this;
    }
    return copyWith(
      underline: u,
      shadow: s,
      pillPaddingScale: padding,
      horizontalPadding: horizontal,
    );
  }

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
    double? horizontalPadding,
  }) => HighlightStyle(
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
    horizontalPadding: horizontalPadding ?? this.horizontalPadding,
  );

  /// 合并两个样式：`other` 中「已开启」的通道覆盖 `base`
  ///
  /// 布尔位（bold/italic）取或——关不掉，与上游一致。
  static HighlightStyle merge(HighlightStyle? base, HighlightStyle other) {
    final current = base ?? const HighlightStyle();
    final otherFill = other.fill != 0;
    return current.copyWith(
      fill: otherFill ? other.fill : current.fill,
      fillShape: otherFill ? other.fillShape : current.fillShape,
      pillPaddingScale: otherFill
          ? other.pillPaddingScale
          : current.pillPaddingScale,
      textColor: other.textColor != 0 ? other.textColor : current.textColor,
      bold: other.bold || current.bold,
      italic: other.italic || current.italic,
      underline: other.underline ?? current.underline,
      strike: other.strike ?? current.strike,
      box: other.box ?? current.box,
      emphasis: other.emphasis ?? current.emphasis,
      shadow: other.shadow ?? current.shadow,
      fontPath: other.fontPath.isNotEmpty ? other.fontPath : current.fontPath,
      fontSize: other.resolvedFontSize ?? current.resolvedFontSize,
      letterSpacing:
          other.resolvedLetterSpacing ?? current.resolvedLetterSpacing,
      horizontalPadding:
          other.resolvedHorizontalPadding ?? current.resolvedHorizontalPadding,
    );
  }

  Map<String, dynamic> toJson() => {
    'fill': fill,
    if (fillShape != null) 'fillShape': fillShape!.name,
    'textColor': textColor,
    'bold': bold,
    'italic': italic,
    if (underline != null) 'underline': underline!.toJson(),
    if (strike != null) 'strike': strike!.toJson(),
    if (box != null) 'box': box!.toJson(),
    if (emphasis != null) 'emphasis': emphasis!.toJson(),
    if (shadow != null) 'shadow': shadow!.toJson(),
    'fontPath': fontPath,
    if (pillPaddingScale != null) 'pillPaddingScale': pillPaddingScale,
    if (fontSize != null) 'fontSize': fontSize,
    if (letterSpacing != null) 'letterSpacing': letterSpacing,
    if (horizontalPadding != null) 'horizontalPadding': horizontalPadding,
  };

  factory HighlightStyle.fromJson(Map<String, dynamic> json) => HighlightStyle(
    fill: _intOf(json['fill']),
    fillShape: json['fillShape'] == null
        ? null
        : HighlightFillShape.values.firstWhere(
            (e) => e.name == json['fillShape'],
            orElse: () => HighlightFillShape.rectangle,
          ),
    textColor: _intOf(json['textColor']),
    bold: json['bold'] as bool? ?? false,
    italic: json['italic'] as bool? ?? false,
    underline: json['underline'] == null
        ? null
        : HighlightUnderline.fromJson(
            Map<String, dynamic>.from(json['underline'] as Map),
          ),
    strike: _decoOf(json['strike']),
    box: _decoOf(json['box']),
    emphasis: _decoOf(json['emphasis']),
    shadow: json['shadow'] == null
        ? null
        : HighlightShadow.fromJson(
            Map<String, dynamic>.from(json['shadow'] as Map),
          ),
    fontPath: json['fontPath'] as String? ?? '',
    pillPaddingScale: _doubleOf(json['pillPaddingScale']),
    fontSize: _doubleOf(json['fontSize']),
    letterSpacing: _doubleOf(json['letterSpacing']),
    horizontalPadding: _doubleOf(json['horizontalPadding']),
  );

  @override
  bool operator ==(Object other) =>
      other is HighlightStyle &&
      other.fill == fill &&
      other.fillShape == fillShape &&
      other.textColor == textColor &&
      other.bold == bold &&
      other.italic == italic &&
      other.underline == underline &&
      other.strike == strike &&
      other.box == box &&
      other.emphasis == emphasis &&
      other.shadow == shadow &&
      other.fontPath == fontPath &&
      other.pillPaddingScale == pillPaddingScale &&
      other.fontSize == fontSize &&
      other.letterSpacing == letterSpacing &&
      other.horizontalPadding == horizontalPadding;

  @override
  int get hashCode => Object.hash(
    fill,
    fillShape,
    textColor,
    bold,
    italic,
    underline,
    strike,
    box,
    emphasis,
    shadow,
    fontPath,
    pillPaddingScale,
    fontSize,
    letterSpacing,
    horizontalPadding,
  );
}

/// 预设色板（对应原项目 help/HighlightColors.kt）
class HighlightColors {
  const HighlightColors._();

  /// 背景色（半透明）
  static const List<int> bg = [
    0x80FFF176,
    0x80AED581,
    0x804FC3F7,
    0x80F06292,
    0x80FFB74D,
  ];

  /// 文字色（不透明）
  static const List<int> text = [
    0xFFD32F2F,
    0xFF1976D2,
    0xFF388E3C,
    0xFFF57C00,
    0xFF7B1FA2,
  ];
}

double? _clampOrNull(double? value, double min, double max) {
  if (value == null || !value.isFinite) return null;
  return value.clamp(min, max).toDouble();
}

int _intOf(Object? value, {int fallback = 0}) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return fallback;
}

double? _doubleOf(Object? value) {
  if (value is double) return value;
  if (value is num) return value.toDouble();
  return null;
}

HighlightDeco? _decoOf(Object? value) {
  if (value == null) return null;
  if (value is int) return HighlightDeco(color: value);
  if (value is Map) {
    return HighlightDeco.fromJson(Map<String, dynamic>.from(value));
  }
  return null;
}
