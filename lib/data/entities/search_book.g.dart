// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'search_book.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SearchBook _$SearchBookFromJson(Map<String, dynamic> json) => SearchBook(
  bookUrl: json['book_url'] as String? ?? '',
  origin: json['origin'] as String? ?? '',
  originName: json['origin_name'] as String? ?? '',
  type: (json['type'] as num?)?.toInt() ?? 8,
  name: json['name'] as String? ?? '',
  author: json['author'] as String? ?? '',
  kind: json['kind'] as String?,
  coverUrl: json['cover_url'] as String?,
  intro: json['intro'] as String?,
  wordCount: json['word_count'] as String?,
  latestChapterTitle: json['latest_chapter_title'] as String?,
  tocUrl: json['toc_url'] as String? ?? '',
  time: (json['time'] as num?)?.toInt() ?? 0,
  variable: json['variable'] as String?,
  originOrder: (json['origin_order'] as num?)?.toInt() ?? 0,
  chapterWordCountText: json['chapter_word_count_text'] as String?,
  chapterWordCount: (json['chapter_word_count'] as num?)?.toInt() ?? -1,
  respondTime: (json['respond_time'] as num?)?.toInt() ?? -1,
);

Map<String, dynamic> _$SearchBookToJson(SearchBook instance) =>
    <String, dynamic>{
      'book_url': instance.bookUrl,
      'origin': instance.origin,
      'origin_name': instance.originName,
      'type': instance.type,
      'name': instance.name,
      'author': instance.author,
      'kind': instance.kind,
      'cover_url': instance.coverUrl,
      'intro': instance.intro,
      'word_count': instance.wordCount,
      'latest_chapter_title': instance.latestChapterTitle,
      'toc_url': instance.tocUrl,
      'time': instance.time,
      'variable': instance.variable,
      'origin_order': instance.originOrder,
      'chapter_word_count_text': instance.chapterWordCountText,
      'chapter_word_count': instance.chapterWordCount,
      'respond_time': instance.respondTime,
    };
