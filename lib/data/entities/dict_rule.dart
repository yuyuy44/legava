import 'package:json_annotation/json_annotation.dart';
import 'package:legado_flutter/models/analyze_rule/analyze_url.dart';
import 'package:legado_flutter/models/analyze_rule/analyze_rule_tool.dart';
import '../../utils/json_utils.dart';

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
      _$DictRuleFromJson(JsonUtils.camelToSnakeKeys(json));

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

  /// 搜索字典（对应原项目 Line 40-48）
  Future<String> search(String word) async {
    // 1. 构建 AnalyzeUrl（对应原项目 Line 41）
    final analyzeUrl = AnalyzeUrl(mUrl: urlRule, key: word);

    // 2. 发送请求获取响应（对应原项目 Line 42）
    final response = await analyzeUrl.getStrResponseAwait();
    final body = response.body;

    // 3. 如果 showRule 为空，直接返回原始内容（对应原项目 Line 43-45）
    if (showRule.isEmpty) {
      return body ?? '';
    }

    // 4. 使用 AnalyzeRule 解析结果（对应原项目 Line 46-47）
    final analyzeRule = AnalyzeRule();
    return await analyzeRule.getStringAsync(showRule, mContent: body);
  }
}
