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

  /// 标题净化脚本（对应上游 `TxtTocRule.replacement`）
  ///
  /// 规则匹配到标题后，把 `result` 交给这段 JS 求值，用返回值当标题。
  /// 空串表示不处理（保持匹配原文）。同时支持 `java.putVolume(title)`
  /// 把当前标题标记成卷名，见 `TextFile` 的目录解析。
  @JsonKey(name: 'replacement', defaultValue: '')
  String replacement;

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
    this.replacement = '',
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
    String? replacement,
    String? example,
    int? serialNumber,
    bool? enable,
  }) {
    return TxtTocRule(
      id: id ?? this.id,
      name: name ?? this.name,
      rule: rule ?? this.rule,
      replacement: replacement ?? this.replacement,
      example: example ?? this.example,
      serialNumber: serialNumber ?? this.serialNumber,
      enable: enable ?? this.enable,
    );
  }

  /// 导入时判断「同 ID 是否真的改了内容」
  ///
  /// 不能直接用 `==`：本类的相等性只看 [id]（Room/Drift 的实体语义），
  /// 同 ID 的两条记录内容不同也会被判成相等，导入预览就会把更新当成「已存在」跳过。
  /// 对应上游 `TxtTocRule.hasSameImportContent`。
  bool hasSameImportContent(TxtTocRule? other) {
    if (other == null) return false;
    return id == other.id &&
        name == other.name &&
        rule == other.rule &&
        replacement == other.replacement &&
        example == other.example &&
        serialNumber == other.serialNumber &&
        enable == other.enable;
  }
}
