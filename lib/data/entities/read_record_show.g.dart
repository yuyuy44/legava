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
      author: json['author'] as String? ?? '',
      lastChapterTitle: json['lastChapterTitle'] as String?,
      lastChapterIndex: (json['lastChapterIndex'] as num?)?.toInt() ?? -1,
      lastChapterPos: (json['lastChapterPos'] as num?)?.toInt() ?? 0,
      coverUrl: json['coverUrl'] as String?,
      displayBookName: json['displayBookName'] as String? ?? '',
      displayAuthor: json['displayAuthor'] as String? ?? '',
    );

Map<String, dynamic> _$ReadRecordShowToJson(ReadRecordShow instance) =>
    <String, dynamic>{
      'bookName': instance.bookName,
      'readTime': instance.readTime,
      'lastRead': instance.lastRead,
      'author': instance.author,
      'lastChapterTitle': instance.lastChapterTitle,
      'lastChapterIndex': instance.lastChapterIndex,
      'lastChapterPos': instance.lastChapterPos,
      'coverUrl': instance.coverUrl,
      'displayBookName': instance.displayBookName,
      'displayAuthor': instance.displayAuthor,
    };
