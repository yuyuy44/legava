/// 弹性子样式
///
/// 对应原项目: data/entities/rule/FlexChildStyle.kt
library;

import 'package:json_annotation/json_annotation.dart';

part 'flex_child_style.g.dart';

/// 弹性盒子子项样式
@JsonSerializable()
class FlexChildStyle {
  /// flex grow
  @JsonKey(name: 'layout_flexGrow', defaultValue: 0.0)
  final double layoutFlexGrow;

  /// flex shrink
  @JsonKey(name: 'layout_flexShrink', defaultValue: 1.0)
  final double layoutFlexShrink;

  /// align self
  @JsonKey(name: 'layout_alignSelf', defaultValue: 'auto')
  final String layoutAlignSelf;

  /// flex basis percent
  @JsonKey(name: 'layout_flexBasisPercent', defaultValue: -1.0)
  final double layoutFlexBasisPercent;

  /// wrap before
  @JsonKey(name: 'layout_wrapBefore', defaultValue: false)
  final bool layoutWrapBefore;

  const FlexChildStyle({
    this.layoutFlexGrow = 0.0,
    this.layoutFlexShrink = 1.0,
    this.layoutAlignSelf = 'auto',
    this.layoutFlexBasisPercent = -1.0,
    this.layoutWrapBefore = false,
  });

  /// 默认样式
  static const defaultStyle = FlexChildStyle();

  factory FlexChildStyle.fromJson(Map<String, dynamic> json) =>
      _$FlexChildStyleFromJson(json);

  /// 宽松数字解析
  ///
  /// 书源里这些字段常被写成字符串（`"0.25"`、`"-1"`），严格 `as num`
  /// 会抛 `type 'String' is not a subtype of type 'double?'`。
  static double? asDouble(dynamic v) {
    if (v == null) return null;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString().trim());
  }

  /// 宽松布尔解析：接受 bool 或 `"true"/"false"/"1"/"0"`
  ///
  /// 典型来源是 `layout_wrapBefore: "false"`——JS 里写成字符串，
  /// 严格 `as bool?` 直接抛类型错误，整个发现页只剩一个错误项。
  static bool? asBool(dynamic v) {
    if (v == null) return null;
    if (v is bool) return v;
    final s = v.toString().trim().toLowerCase();
    if (s == 'true' || s == '1') return true;
    if (s == 'false' || s == '0') return false;
    return null;
  }

  /// 宽松字符串解析
  static String? asString(dynamic v) => v?.toString();

  Map<String, dynamic> toJson() => _$FlexChildStyleToJson(this);

  /// 获取align self值
  int getAlignSelf() {
    switch (layoutAlignSelf) {
      case 'auto':
        return -1;
      case 'flex_start':
        return 0;
      case 'flex_end':
        return 1;
      case 'center':
        return 2;
      case 'baseline':
        return 3;
      case 'stretch':
        return 4;
      default:
        return -1;
    }
  }

  FlexChildStyle copyWith({
    double? layoutFlexGrow,
    double? layoutFlexShrink,
    String? layoutAlignSelf,
    double? layoutFlexBasisPercent,
    bool? layoutWrapBefore,
  }) {
    return FlexChildStyle(
      layoutFlexGrow: layoutFlexGrow ?? this.layoutFlexGrow,
      layoutFlexShrink: layoutFlexShrink ?? this.layoutFlexShrink,
      layoutAlignSelf: layoutAlignSelf ?? this.layoutAlignSelf,
      layoutFlexBasisPercent:
          layoutFlexBasisPercent ?? this.layoutFlexBasisPercent,
      layoutWrapBefore: layoutWrapBefore ?? this.layoutWrapBefore,
    );
  }

  @override
  String toString() {
    return 'FlexChildStyle(grow: $layoutFlexGrow, shrink: $layoutFlexShrink, alignSelf: $layoutAlignSelf)';
  }
}
