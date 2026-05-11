import 'package:json_annotation/json_annotation.dart';

part 'dict_rule.g.dart';

/// 字典规则实体类 - 对应原 Android 项目的 DictRule.kt
@JsonSerializable()
class DictRule {
  // 名称（主键）
  @JsonKey(name: 'name', defaultValue: '')
  String name;

  // URL规则
  @JsonKey(name: 'url_rule', defaultValue: '')
  String urlRule;

  // 显示规则
  @JsonKey(name: 'show_rule', defaultValue: '')
  String showRule;

  // 是否启用
  @JsonKey(name: 'enabled', defaultValue: true)
  bool enabled;

  // 排序号
  @JsonKey(name: 'sort_number', defaultValue: 0)
  int sortNumber;

  DictRule({
    this.name = '',
    this.urlRule = '',
    this.showRule = '',
    this.enabled = true,
    this.sortNumber = 0,
  });

  factory DictRule.fromJson(Map<String, dynamic> json) =>
      _$DictRuleFromJson(json);

  Map<String, dynamic> toJson() => _$DictRuleToJson(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is DictRule && other.name == name;
  }

  @override
  int get hashCode => name.hashCode;

  DictRule copyWith({
    String? name,
    String? urlRule,
    String? showRule,
    bool? enabled,
    int? sortNumber,
  }) {
    return DictRule(
      name: name ?? this.name,
      urlRule: urlRule ?? this.urlRule,
      showRule: showRule ?? this.showRule,
      enabled: enabled ?? this.enabled,
      sortNumber: sortNumber ?? this.sortNumber,
    );
  }
}
