// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'read_record_show.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ReadRecordShow _$ReadRecordShowFromJson(Map<String, dynamic> json) =>
    ReadRecordShow(
      bookName: json['bookName'] as String? ?? '',
      readTime: (json['readTime'] as num?)?.toInt() ?? 0,
      lastRead: (json['lastRead'] as num?)?.toInt() ?? 0,
    );

Map<String, dynamic> _$ReadRecordShowToJson(ReadRecordShow instance) =>
    <String, dynamic>{
      'bookName': instance.bookName,
      'readTime': instance.readTime,
      'lastRead': instance.lastRead,
    };
