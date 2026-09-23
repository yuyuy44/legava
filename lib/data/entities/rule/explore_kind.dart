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

  /// 类型
  ///
  /// 原项目支持 `button`：该项不是分类链接，而是一个可点击的按钮，
  /// 点击时执行 [action] 里的 JS（用于频道切换、分组折叠、筛选等交互）。
  /// 早期实现缺少该字段，导致这类书源的发现页按钮点了没反应。
  final String? type;

  /// 按钮点击时执行的 JS（仅 [type] 为 button 时有意义）
  final String? action;

  /// 样式
  final FlexChildStyle? style;
  
  const ExploreKind({
    this.title = '',
    this.url,
    this.type,
    this.action,
    this.style,
  });

  /// 是否为按钮项
  bool get isButton =>
      type != null && type!.toLowerCase() == 'button' && action != null;
  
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
    String? type,
    String? action,
    FlexChildStyle? style,
  }) {
    return ExploreKind(
      title: title ?? this.title,
      url: url ?? this.url,
      type: type ?? this.type,
      action: action ?? this.action,
      style: style ?? this.style,
    );
  }
  
  @override
  String toString() {
    return 'ExploreKind(title: $title, url: $url)';
  }
}
