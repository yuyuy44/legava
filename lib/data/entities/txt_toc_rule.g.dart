// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'txt_toc_rule.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

TxtTocRule _$TxtTocRuleFromJson(Map<String, dynamic> json) => TxtTocRule(
  id: (json['id'] as num?)?.toInt(),
  name: json['name'] as String? ?? '',
  rule: json['rule'] as String? ?? '',
  replacement: json['replacement'] as String? ?? '',
  example: json['example'] as String?,
  serialNumber: (json['serial_number'] as num?)?.toInt() ?? -1,
  enable: json['enable'] as bool? ?? true,
);

Map<String, dynamic> _$TxtTocRuleToJson(TxtTocRule instance) =>
    <String, dynamic>{
      'id': instance.id,
      'name': instance.name,
      'rule': instance.rule,
      'replacement': instance.replacement,
      'example': instance.example,
      'serial_number': instance.serialNumber,
      'enable': instance.enable,
    };
