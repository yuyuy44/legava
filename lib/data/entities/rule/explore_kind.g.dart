// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'explore_kind.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ExploreKind _$ExploreKindFromJson(Map<String, dynamic> json) => ExploreKind(
  title: json['title'] as String? ?? '',
  url: json['url'] as String?,
  type: json['type'] as String?,
  action: json['action'] as String?,
  style: json['style'] == null
      ? null
      : FlexChildStyle.fromJson(json['style'] as Map<String, dynamic>),
);

Map<String, dynamic> _$ExploreKindToJson(ExploreKind instance) =>
    <String, dynamic>{
      'title': instance.title,
      'url': instance.url,
      'type': instance.type,
      'action': instance.action,
      'style': instance.style,
    };
