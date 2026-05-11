// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'keyboard_assist.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

KeyboardAssist _$KeyboardAssistFromJson(Map<String, dynamic> json) =>
    KeyboardAssist(
      type: (json['type'] as num?)?.toInt() ?? 0,
      key: json['key'] as String? ?? '',
      value: json['value'] as String? ?? '',
      serialNo: (json['serial_no'] as num?)?.toInt() ?? 0,
    );

Map<String, dynamic> _$KeyboardAssistToJson(KeyboardAssist instance) =>
    <String, dynamic>{
      'type': instance.type,
      'key': instance.key,
      'value': instance.value,
      'serial_no': instance.serialNo,
    };
