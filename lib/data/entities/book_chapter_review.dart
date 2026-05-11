/// 章节评论实体
/// 
/// 对应原项目: data/entities/BookChapterReview.kt
library;

import 'package:json_annotation/json_annotation.dart';

part 'book_chapter_review.g.dart';

/// 章节评论
@JsonSerializable()
class BookChapterReview {
  /// 书籍ID
  @JsonKey(defaultValue: 0)
  final int bookId;
  
  /// 章节ID
  @JsonKey(defaultValue: 0)
  final int chapterId;
  
  /// 摘要URL
  @JsonKey(defaultValue: '')
  final String summaryUrl;
  
  const BookChapterReview({
    this.bookId = 0,
    this.chapterId = 0,
    this.summaryUrl = '',
  });
  
  factory BookChapterReview.fromJson(Map<String, dynamic> json) =>
      _$BookChapterReviewFromJson(json);
  
  Map<String, dynamic> toJson() => _$BookChapterReviewToJson(this);
  
  BookChapterReview copyWith({
    int? bookId,
    int? chapterId,
    String? summaryUrl,
  }) {
    return BookChapterReview(
      bookId: bookId ?? this.bookId,
      chapterId: chapterId ?? this.chapterId,
      summaryUrl: summaryUrl ?? this.summaryUrl,
    );
  }
  
  @override
  String toString() {
    return 'BookChapterReview(bookId: $bookId, chapterId: $chapterId, summaryUrl: $summaryUrl)';
  }
  
  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    
    return other is BookChapterReview &&
        other.bookId == bookId &&
        other.chapterId == chapterId &&
        other.summaryUrl == summaryUrl;
  }
  
  @override
  int get hashCode => bookId.hashCode ^ chapterId.hashCode ^ summaryUrl.hashCode;
}
