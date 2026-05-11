// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'rss_read_record.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

RssReadRecord _$RssReadRecordFromJson(Map<String, dynamic> json) =>
    RssReadRecord(
      record: json['record'] as String? ?? '',
      title: json['title'] as String?,
      readTime: (json['read_time'] as num?)?.toInt(),
      read: json['read'] as bool? ?? true,
    );

Map<String, dynamic> _$RssReadRecordToJson(RssReadRecord instance) =>
    <String, dynamic>{
      'record': instance.record,
      'title': instance.title,
      'read_time': instance.readTime,
      'read': instance.read,
    };
