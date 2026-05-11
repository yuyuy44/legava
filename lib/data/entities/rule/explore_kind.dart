/// 发现分类
/// 
/// 对应原项目: data/entities/rule/ExploreKind.kt
library;

import 'package:json_annotation/json_annotation.dart';
import 'flex_child_style.dart';

part 'explore_kind.g.dart';

/// 发现分类
@JsonSerializable()
class ExploreKind {
  /// 标题
  @JsonKey(defaultValue: '')
  final String title;
  
  /// URL
  final String? url;
  
  /// 样式
  final FlexChildStyle? style;
  
  const ExploreKind({
    this.title = '',
    this.url,
    this.style,
  });
  
  factory ExploreKind.fromJson(Map<String, dynamic> json) =>
      _$ExploreKindFromJson(json);
  
  Map<String, dynamic> toJson() => _$ExploreKindToJson(this);
  
  /// 获取样式（如果为空则返回默认样式）
  FlexChildStyle getStyle() {
    return style ?? FlexChildStyle.defaultStyle;
  }
  
  ExploreKind copyWith({
    String? title,
    String? url,
    FlexChildStyle? style,
  }) {
    return ExploreKind(
      title: title ?? this.title,
      url: url ?? this.url,
      style: style ?? this.style,
    );
  }
  
  @override
  String toString() {
    return 'ExploreKind(title: $title, url: $url)';
  }
}
