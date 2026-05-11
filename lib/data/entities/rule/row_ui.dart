/// 行UI配置
/// 
/// 对应原项目: data/entities/rule/RowUi.kt
library;

import 'package:json_annotation/json_annotation.dart';
import 'flex_child_style.dart';

part 'row_ui.g.dart';

/// 行UI配置
@JsonSerializable()
class RowUi {
  /// 名称
  @JsonKey(defaultValue: '')
  final String name;
  
  /// 类型
  @JsonKey(defaultValue: 'text')
  final String type;
  
  /// 动作
  final String? action;
  
  /// 样式
  final FlexChildStyle? style;
  
  const RowUi({
    this.name = '',
    this.type = 'text',
    this.action,
    this.style,
  });
  
  factory RowUi.fromJson(Map<String, dynamic> json) =>
      _$RowUiFromJson(json);
  
  Map<String, dynamic> toJson() => _$RowUiToJson(this);
  
  /// 获取样式（如果为空则返回默认样式）
  FlexChildStyle getStyle() {
    return style ?? FlexChildStyle.defaultStyle;
  }
  
  RowUi copyWith({
    String? name,
    String? type,
    String? action,
    FlexChildStyle? style,
  }) {
    return RowUi(
      name: name ?? this.name,
      type: type ?? this.type,
      action: action ?? this.action,
      style: style ?? this.style,
    );
  }
  
  @override
  String toString() {
    return 'RowUi(name: $name, type: $type, action: $action)';
  }
}

/// UI类型常量
class RowUiType {
  static const String text = 'text';
  static const String password = 'password';
  static const String button = 'button';
}
