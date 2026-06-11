import 'package:json_annotation/json_annotation.dart';
import '../../utils/json_utils.dart';

part 'bookmark.g.dart';

/// 书签实体类 - 对应原 Android 项目的 Bookmark.kt
@JsonSerializable()
class Bookmark {
  // 时间戳（主键）
  @JsonKey(name: 'time', defaultValue: 0)
  int time;

  // 书名
  @JsonKey(name: 'book_name', defaultValue: '')
  String bookName;

  // 作者
  @JsonKey(name: 'book_author', defaultValue: '')
  String bookAuthor;

  // 章节索引
  @JsonKey(name: 'chapter_index', defaultValue: 0)
  int chapterIndex;

  // 章节位置
  @JsonKey(name: 'chapter_pos', defaultValue: 0)
  int chapterPos;

  // 章节名称
  @JsonKey(name: 'chapter_name', defaultValue: '')
  String chapterName;

  // 书本文本
  @JsonKey(name: 'book_text', defaultValue: '')
  String bookText;

  // 书签内容
  @JsonKey(name: 'content', defaultValue: '')
  String content;

  Bookmark({
    int? time,
    this.bookName = '',
    this.bookAuthor = '',
    this.chapterIndex = 0,
    this.chapterPos = 0,
    this.chapterName = '',
    this.bookText = '',
    this.content = '',
  }) : time = time ?? DateTime.now().millisecondsSinceEpoch;

  factory Bookmark.fromJson(Map<String, dynamic> json) =>
      _$BookmarkFromJson(JsonUtils.camelToSnakeKeys(json));
  
  Map<String, dynamic> toJson() => _$BookmarkToJson(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Bookmark && other.time == time;
  }

  @override
  int get hashCode => time.hashCode;

  Bookmark copyWith({
    int? time,
    String? bookName,
    String? bookAuthor,
    int? chapterIndex,
    int? chapterPos,
    String? chapterName,
    String? bookText,
    String? content,
  }) {
    return Bookmark(
      time: time ?? this.time,
      bookName: bookName ?? this.bookName,
      bookAuthor: bookAuthor ?? this.bookAuthor,
      chapterIndex: chapterIndex ?? this.chapterIndex,
      chapterPos: chapterPos ?? this.chapterPos,
      chapterName: chapterName ?? this.chapterName,
      bookText: bookText ?? this.bookText,
      content: content ?? this.content,
    );
  }
}
