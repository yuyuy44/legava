/// 弹性子样式
/// 
/// 对应原项目: data/entities/rule/FlexChildStyle.kt
library;

import 'package:json_annotation/json_annotation.dart';
import '../../../utils/json_utils.dart';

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
      _$FlexChildStyleFromJson(JsonUtils.camelToSnakeKeys(json));
  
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
      layoutFlexBasisPercent: layoutFlexBasisPercent ?? this.layoutFlexBasisPercent,
      layoutWrapBefore: layoutWrapBefore ?? this.layoutWrapBefore,
    );
  }
  
  @override
  String toString() {
    return 'FlexChildStyle(grow: $layoutFlexGrow, shrink: $layoutFlexShrink, alignSelf: $layoutAlignSelf)';
  }
}
