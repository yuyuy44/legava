// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'book_chapter_review.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

BookChapterReview _$BookChapterReviewFromJson(Map<String, dynamic> json) =>
    BookChapterReview(
      bookId: (json['bookId'] as num?)?.toInt() ?? 0,
      chapterId: (json['chapterId'] as num?)?.toInt() ?? 0,
      summaryUrl: json['summaryUrl'] as String? ?? '',
    );

Map<String, dynamic> _$BookChapterReviewToJson(BookChapterReview instance) =>
    <String, dynamic>{
      'bookId': instance.bookId,
      'chapterId': instance.chapterId,
      'summaryUrl': instance.summaryUrl,
    };
