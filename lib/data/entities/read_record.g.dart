// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'read_record.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ReadRecord _$ReadRecordFromJson(Map<String, dynamic> json) => ReadRecord(
  deviceId: json['deviceId'] as String? ?? '',
  bookName: json['bookName'] as String? ?? '',
  readTime: (json['readTime'] as num?)?.toInt() ?? 0,
  lastRead: (json['lastRead'] as num?)?.toInt(),
);

Map<String, dynamic> _$ReadRecordToJson(ReadRecord instance) =>
    <String, dynamic>{
      'deviceId': instance.deviceId,
      'bookName': instance.bookName,
      'readTime': instance.readTime,
      'lastRead': instance.lastRead,
    };
