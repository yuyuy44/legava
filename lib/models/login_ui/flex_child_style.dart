/// 登录 UI 行的布局样式（对应原项目 FlexChildStyle.kt）
///
/// 字段沿用 Android FlexboxLayout.LayoutParams 的取值，便于直接照搬书源里
/// 已有的 JSON；Flutter 侧由 [RowUi] 的渲染代码映射到 Row/Expanded/Flexible。
class FlexChildStyle {
  final double flexGrow;
  final double flexShrink;
  final String alignSelf;
  final double flexBasisPercent;
  final bool wrapBefore;

  /// 自定义的内部水平对齐属性
  final String justifySelf;

  const FlexChildStyle({
    this.flexGrow = 0,
    this.flexShrink = 1,
    this.alignSelf = 'auto',
    this.flexBasisPercent = -1,
    this.wrapBefore = false,
    this.justifySelf = 'auto',
  });

  static const defaultStyle = FlexChildStyle();

  /// JSON key 沿用 `layout_xxx` 前缀（书源里已是这个写法）
  factory FlexChildStyle.fromJson(Map<String, dynamic> json) {
    return FlexChildStyle(
      flexGrow: (json['layout_flexGrow'] as num?)?.toDouble() ?? 0,
      flexShrink: (json['layout_flexShrink'] as num?)?.toDouble() ?? 1,
      alignSelf: json['layout_alignSelf'] as String? ?? 'auto',
      flexBasisPercent:
          (json['layout_flexBasisPercent'] as num?)?.toDouble() ?? -1,
      wrapBefore: json['layout_wrapBefore'] as bool? ?? false,
      justifySelf: json['layout_justifySelf'] as String? ?? 'auto',
    );
  }

  Map<String, dynamic> toJson() => {
        'layout_flexGrow': flexGrow,
        'layout_flexShrink': flexShrink,
        'layout_alignSelf': alignSelf,
        'layout_flexBasisPercent': flexBasisPercent,
        'layout_wrapBefore': wrapBefore,
        'layout_justifySelf': justifySelf,
      };
}
