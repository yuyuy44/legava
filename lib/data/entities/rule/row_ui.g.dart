// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'row_ui.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

RowUi _$RowUiFromJson(Map<String, dynamic> json) => RowUi(
  name: json['name'] as String? ?? '',
  type: json['type'] as String? ?? 'text',
  action: json['action'] as String?,
  chars: (json['chars'] as List<dynamic>?)?.map((e) => e as String?).toList(),
  defaultValue: json['default'] as String?,
  viewName: json['viewName'] as String?,
  key: json['key'] as String?,
  hint: json['hint'] as String?,
  value: json['value'] as String?,
  options: (json['options'] as List<dynamic>?)
      ?.map((e) => e as String)
      .toList(),
  countdown: (json['countdown'] as num?)?.toInt(),
  style: json['style'] == null
      ? null
      : FlexChildStyle.fromJson(json['style'] as Map<String, dynamic>),
);

Map<String, dynamic> _$RowUiToJson(RowUi instance) => <String, dynamic>{
  'name': instance.name,
  'type': instance.type,
  'action': instance.action,
  'chars': instance.chars,
  'default': instance.defaultValue,
  'viewName': instance.viewName,
  'key': instance.key,
  'hint': instance.hint,
  'value': instance.value,
  'options': instance.options,
  'countdown': instance.countdown,
  'style': instance.style,
};
