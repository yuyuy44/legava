/// 书籍阅读进度实体
/// 
/// 对应原项目: data/entities/BookProgress.kt
library;

import 'package:json_annotation/json_annotation.dart';
import 'book.dart';

part 'book_progress.g.dart';

/// 书籍阅读进度
@JsonSerializable()
class BookProgress {
  /// 书名
  final String name;
  
  /// 作者
  final String author;
  
  /// 当前章节索引
  @JsonKey(name: 'durChapterIndex')
  final int durChapterIndex;
  
  /// 当前章节位置
  @JsonKey(name: 'durChapterPos')
  final int durChapterPos;
  
  /// 当前章节时间戳
  @JsonKey(name: 'durChapterTime')
  final int durChapterTime;
  
  /// 当前章节标题
  @JsonKey(name: 'durChapterTitle')
  final String? durChapterTitle;
  
  const BookProgress({
    required this.name,
    required this.author,
    required this.durChapterIndex,
    required this.durChapterPos,
    required this.durChapterTime,
    this.durChapterTitle,
  });
  
  /// 从Book对象创建
  factory BookProgress.fromBook(Book book) {
    return BookProgress(
      name: book.name,
      author: book.author,
      durChapterIndex: book.durChapterIndex,
      durChapterPos: book.durChapterPos,
      durChapterTime: book.durChapterTime,
      durChapterTitle: book.durChapterTitle,
    );
  }
  
  factory BookProgress.fromJson(Map<String, dynamic> json) =>
      _$BookProgressFromJson(json);
  
  Map<String, dynamic> toJson() => _$BookProgressToJson(this);
  
  BookProgress copyWith({
    String? name,
    String? author,
    int? durChapterIndex,
    int? durChapterPos,
    int? durChapterTime,
    String? durChapterTitle,
  }) {
    return BookProgress(
      name: name ?? this.name,
      author: author ?? this.author,
      durChapterIndex: durChapterIndex ?? this.durChapterIndex,
      durChapterPos: durChapterPos ?? this.durChapterPos,
      durChapterTime: durChapterTime ?? this.durChapterTime,
      durChapterTitle: durChapterTitle ?? this.durChapterTitle,
    );
  }
  
  @override
  String toString() {
    return 'BookProgress(name: $name, author: $author, durChapterIndex: $durChapterIndex, durChapterPos: $durChapterPos, durChapterTime: $durChapterTime, durChapterTitle: $durChapterTitle)';
  }
  
  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    
    return other is BookProgress &&
        other.name == name &&
        other.author == author &&
        other.durChapterIndex == durChapterIndex &&
        other.durChapterPos == durChapterPos &&
        other.durChapterTime == durChapterTime &&
        other.durChapterTitle == durChapterTitle;
  }
  
  @override
  int get hashCode {
    return name.hashCode ^
        author.hashCode ^
        durChapterIndex.hashCode ^
        durChapterPos.hashCode ^
        durChapterTime.hashCode ^
        (durChapterTitle?.hashCode ?? 0);
  }
}
