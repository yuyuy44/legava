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
      origin: json['origin'] as String? ?? '',
      sort: json['sort'] as String? ?? '',
      image: json['image'] as String?,
      type: (json['type'] as num?)?.toInt() ?? 0,
      durPos: (json['dur_pos'] as num?)?.toInt() ?? 0,
      pubDate: json['pub_date'] as String?,
    );

Map<String, dynamic> _$RssReadRecordToJson(RssReadRecord instance) =>
    <String, dynamic>{
      'record': instance.record,
      'title': instance.title,
      'read_time': instance.readTime,
      'read': instance.read,
      'origin': instance.origin,
      'sort': instance.sort,
      'image': instance.image,
      'type': instance.type,
      'dur_pos': instance.durPos,
      'pub_date': instance.pubDate,
    };
