/// 弹性子样式
///
/// 对应原项目: data/entities/rule/FlexChildStyle.kt
library;

import 'dart:ui' show TextAlign;

import 'package:json_annotation/json_annotation.dart';

part 'flex_child_style.g.dart';

/// 弹性盒子子项样式
@JsonSerializable()
class FlexChildStyle {
  // 书源常把数值/布尔写成字符串（"0.25"、"false"），
  // 用 fromJson 走宽松解析；写在注解里而不是手改生成文件，
  // 否则 build_runner 重新生成时会被覆盖（曾因此回归）。
  /// flex grow
  @JsonKey(
    name: 'layout_flexGrow',
    defaultValue: 0.0,
    fromJson: FlexChildStyle.asDouble,
  )
  final double layoutFlexGrow;

  /// flex shrink
  @JsonKey(
    name: 'layout_flexShrink',
    defaultValue: 1.0,
    fromJson: FlexChildStyle.asDouble,
  )
  final double layoutFlexShrink;

  /// align self
  @JsonKey(
    name: 'layout_alignSelf',
    defaultValue: 'auto',
    fromJson: FlexChildStyle.asString,
  )
  final String layoutAlignSelf;

  /// flex basis percent
  @JsonKey(
    name: 'layout_flexBasisPercent',
    defaultValue: -1.0,
    fromJson: FlexChildStyle.asDouble,
  )
  final double layoutFlexBasisPercent;

  /// wrap before
  @JsonKey(
    name: 'layout_wrapBefore',
    defaultValue: false,
    fromJson: FlexChildStyle.asBool,
  )
  final bool layoutWrapBefore;

  /// 自定义的内部水平对齐（对应上游 FlexChildStyle.layout_justifySelf）
  ///
  /// 上游在 ExploreAdapter / SourceLoginDialog 里按值决定子项靠左/靠右/居中，
  /// 书源用它排版发现页分类与登录表单。默认 `auto`。
  @JsonKey(
    name: 'layout_justifySelf',
    defaultValue: 'auto',
    fromJson: FlexChildStyle.asString,
  )
  final String layoutJustifySelf;

  const FlexChildStyle({
    this.layoutFlexGrow = 0.0,
    this.layoutFlexShrink = 1.0,
    this.layoutAlignSelf = 'auto',
    this.layoutFlexBasisPercent = -1.0,
    this.layoutWrapBefore = false,
    this.layoutJustifySelf = 'auto',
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

  /// 内部水平对齐（对应上游 ExploreAdapter 对 layout_justifySelf 的 when）
  ///
  /// - `flex_start` → 靠左
  /// - `flex_end`   → 靠右
  /// - 其余（含 `auto`）→ 居中
  ///
  /// 上游作用在 TextView 的 gravity 上，本端用 Text.textAlign 表达。
  static TextAlign justifyTextAlign(String justifySelf) {
    switch (justifySelf) {
      case 'flex_start':
        return TextAlign.left;
      case 'flex_end':
        return TextAlign.right;
      default:
        return TextAlign.center;
    }
  }

  TextAlign get justifyAlign => justifyTextAlign(layoutJustifySelf);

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
    String? layoutJustifySelf,
  }) {
    return FlexChildStyle(
      layoutFlexGrow: layoutFlexGrow ?? this.layoutFlexGrow,
      layoutFlexShrink: layoutFlexShrink ?? this.layoutFlexShrink,
      layoutAlignSelf: layoutAlignSelf ?? this.layoutAlignSelf,
      layoutFlexBasisPercent:
          layoutFlexBasisPercent ?? this.layoutFlexBasisPercent,
      layoutWrapBefore: layoutWrapBefore ?? this.layoutWrapBefore,
      layoutJustifySelf: layoutJustifySelf ?? this.layoutJustifySelf,
    );
  }

  @override
  String toString() {
    return 'FlexChildStyle(grow: $layoutFlexGrow, shrink: $layoutFlexShrink, alignSelf: $layoutAlignSelf)';
  }
}
