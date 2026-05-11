// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'book_progress.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

BookProgress _$BookProgressFromJson(Map<String, dynamic> json) => BookProgress(
  name: json['name'] as String,
  author: json['author'] as String,
  durChapterIndex: (json['durChapterIndex'] as num).toInt(),
  durChapterPos: (json['durChapterPos'] as num).toInt(),
  durChapterTime: (json['durChapterTime'] as num).toInt(),
  durChapterTitle: json['durChapterTitle'] as String?,
);

Map<String, dynamic> _$BookProgressToJson(BookProgress instance) =>
    <String, dynamic>{
      'name': instance.name,
      'author': instance.author,
      'durChapterIndex': instance.durChapterIndex,
      'durChapterPos': instance.durChapterPos,
      'durChapterTime': instance.durChapterTime,
      'durChapterTitle': instance.durChapterTitle,
    };
