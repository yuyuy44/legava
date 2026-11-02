// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'book_chapter.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

BookChapter _$BookChapterFromJson(Map<String, dynamic> json) => BookChapter(
  url: json['url'] as String? ?? '',
  bookUrl: json['book_url'] as String? ?? '',
  title: json['title'] as String? ?? '',
  isVolume: json['is_volume'] as bool? ?? false,
  baseUrl: json['base_url'] as String? ?? '',
  index: (json['index'] as num?)?.toInt() ?? 0,
  isVip: json['is_vip'] as bool? ?? false,
  isPay: json['is_pay'] as bool? ?? false,
  imgUrl: json['img_url'] as String?,
  resourceUrl: json['resource_url'] as String?,
  tag: json['tag'] as String?,
  wordCount: json['word_count'] as String?,
  start: (json['start'] as num?)?.toInt(),
  end: (json['end'] as num?)?.toInt(),
  variable: json['variable'] as String?,
  startFragmentId: json['start_fragment_id'] as String?,
  endFragmentId: json['end_fragment_id'] as String?,
  titleMD5: json['title_md5'] as String?,
);

Map<String, dynamic> _$BookChapterToJson(BookChapter instance) =>
    <String, dynamic>{
      'url': instance.url,
      'book_url': instance.bookUrl,
      'title': instance.title,
      'is_volume': instance.isVolume,
      'base_url': instance.baseUrl,
      'index': instance.index,
      'is_vip': instance.isVip,
      'is_pay': instance.isPay,
      'img_url': instance.imgUrl,
      'resource_url': instance.resourceUrl,
      'tag': instance.tag,
      'word_count': instance.wordCount,
      'start': instance.start,
      'end': instance.end,
      'variable': instance.variable,
      'start_fragment_id': instance.startFragmentId,
      'end_fragment_id': instance.endFragmentId,
      'title_md5': instance.titleMD5,
    };
