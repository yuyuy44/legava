import 'package:json_annotation/json_annotation.dart';
import '../../utils/json_utils.dart';

part 'txt_toc_rule.g.dart';

/// TXT目录规则实体类 - 对应原 Android 项目的 TxtTocRule.kt
/// 
/// 用于解析TXT文件的章节目录
@JsonSerializable()
class TxtTocRule {
  // 主键ID（时间戳）
  @JsonKey(name: 'id')
  int id;

  // 规则名称
  @JsonKey(name: 'name', defaultValue: '')
  String name;

  // 目录规则（正则表达式）
  @JsonKey(name: 'rule', defaultValue: '')
  String rule;

  // 示例文本
  @JsonKey(name: 'example')
  String? example;

  // 序号
  @JsonKey(name: 'serial_number', defaultValue: -1)
  int serialNumber;

  // 是否启用
  @JsonKey(name: 'enable', defaultValue: true)
  bool enable;

  TxtTocRule({
    int? id,
    this.name = '',
    this.rule = '',
    this.example,
    this.serialNumber = -1,
    this.enable = true,
  }) : id = id ?? DateTime.now().millisecondsSinceEpoch;

  factory TxtTocRule.fromJson(Map<String, dynamic> json) => _$TxtTocRuleFromJson(JsonUtils.camelToSnakeKeys(json));

  Map<String, dynamic> toJson() => _$TxtTocRuleToJson(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is TxtTocRule && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;

  /// 复制并修改
  TxtTocRule copyWith({
    int? id,
    String? name,
    String? rule,
    String? example,
    int? serialNumber,
    bool? enable,
  }) {
    return TxtTocRule(
      id: id ?? this.id,
      name: name ?? this.name,
      rule: rule ?? this.rule,
      example: example ?? this.example,
      serialNumber: serialNumber ?? this.serialNumber,
      enable: enable ?? this.enable,
    );
  }
}
