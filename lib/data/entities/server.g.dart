// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'server.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Server _$ServerFromJson(Map<String, dynamic> json) => Server(
  id: (json['id'] as num?)?.toInt(),
  name: json['name'] as String? ?? '',
  type: (json['type'] as num?)?.toInt() ?? 0,
  config: json['config'] as String?,
  sortNumber: (json['sort_number'] as num?)?.toInt() ?? 0,
);

Map<String, dynamic> _$ServerToJson(Server instance) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'type': instance.type,
  'config': instance.config,
  'sort_number': instance.sortNumber,
};

WebDavConfig _$WebDavConfigFromJson(Map<String, dynamic> json) => WebDavConfig(
  url: json['url'] as String? ?? '',
  username: json['username'] as String? ?? '',
  password: json['password'] as String? ?? '',
);

Map<String, dynamic> _$WebDavConfigToJson(WebDavConfig instance) =>
    <String, dynamic>{
      'url': instance.url,
      'username': instance.username,
      'password': instance.password,
    };
