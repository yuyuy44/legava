// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'row_ui.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

RowUi _$RowUiFromJson(Map<String, dynamic> json) => RowUi(
  name: json['name'] as String? ?? '',
  type: json['type'] as String? ?? 'text',
  action: json['action'] as String?,
  style: json['style'] == null
      ? null
      : FlexChildStyle.fromJson(json['style'] as Map<String, dynamic>),
);

Map<String, dynamic> _$RowUiToJson(RowUi instance) => <String, dynamic>{
  'name': instance.name,
  'type': instance.type,
  'action': instance.action,
  'style': instance.style,
};
