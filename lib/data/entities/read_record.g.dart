// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'read_record.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ReadRecord _$ReadRecordFromJson(Map<String, dynamic> json) => ReadRecord(
  deviceId: json['deviceId'] as String? ?? '',
  bookName: json['bookName'] as String? ?? '',
  author: json['author'] as String? ?? '',
  readTime: (json['readTime'] as num?)?.toInt() ?? 0,
  lastRead: (json['lastRead'] as num?)?.toInt(),
  lastChapterTitle: json['lastChapterTitle'] as String?,
  lastChapterIndex: (json['lastChapterIndex'] as num?)?.toInt() ?? -1,
  lastChapterPos: (json['lastChapterPos'] as num?)?.toInt() ?? 0,
  coverUrl: json['coverUrl'] as String?,
  resolvedAuthor: json['resolvedAuthor'] as String?,
  displayBookName: json['displayBookName'] as String? ?? '',
  displayAuthor: json['displayAuthor'] as String? ?? '',
  metadataEditedAt: (json['metadataEditedAt'] as num?)?.toInt() ?? 0,
);

Map<String, dynamic> _$ReadRecordToJson(ReadRecord instance) =>
    <String, dynamic>{
      'deviceId': instance.deviceId,
      'bookName': instance.bookName,
      'author': instance.author,
      'readTime': instance.readTime,
      'lastRead': instance.lastRead,
      'lastChapterTitle': instance.lastChapterTitle,
      'lastChapterIndex': instance.lastChapterIndex,
      'lastChapterPos': instance.lastChapterPos,
      'coverUrl': instance.coverUrl,
      'resolvedAuthor': instance.resolvedAuthor,
      'displayBookName': instance.displayBookName,
      'displayAuthor': instance.displayAuthor,
      'metadataEditedAt': instance.metadataEditedAt,
    };
