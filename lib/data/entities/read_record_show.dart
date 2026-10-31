import 'package:json_annotation/json_annotation.dart';

part 'read_record_show.g.dart';

/// 阅读记录展示实体类 - 对应原 Android 项目的 ReadRecordShow.kt
@JsonSerializable()
class ReadRecordShow {
  // 书名
  @JsonKey(name: 'bookName', defaultValue: '')
  String bookName;

  // 总阅读时间（秒）
  @JsonKey(name: 'readTime', defaultValue: 0)
  int readTime;

  // 最后阅读时间（时间戳）
  @JsonKey(name: 'lastRead', defaultValue: 0)
  int lastRead;

  // 作者（同名不同作者分别成行）
  @JsonKey(name: 'author', defaultValue: '')
  String author;

  // 最后阅读章节标题
  @JsonKey(name: 'lastChapterTitle')
  String? lastChapterTitle;

  // 最后阅读章节序号（-1 表示未知）
  @JsonKey(name: 'lastChapterIndex', defaultValue: -1)
  int lastChapterIndex;

  /// 最后阅读位置（章节内偏移），用于点击记录回到原位置
  @JsonKey(name: 'lastChapterPos', defaultValue: 0)
  int lastChapterPos;

  // 封面快照 URL
  @JsonKey(name: 'coverUrl')
  String? coverUrl;

  /// 展示用书名（用户手动改过则与 [bookName] 不同）
  @JsonKey(name: 'displayBookName', defaultValue: '')
  String displayBookName;

  /// 展示用作者
  @JsonKey(name: 'displayAuthor', defaultValue: '')
  String displayAuthor;

  ReadRecordShow({
    this.bookName = '',
    this.readTime = 0,
    this.lastRead = 0,
    this.author = '',
    this.lastChapterTitle,
    this.lastChapterIndex = -1,
    this.lastChapterPos = 0,
    this.coverUrl,
    this.displayBookName = '',
    this.displayAuthor = '',
  });

  /// 列表里显示的书名：展示名为空时退回身份键
  String get shownBookName =>
      displayBookName.isNotEmpty ? displayBookName : bookName;

  /// 列表里显示的作者：展示名为空时退回身份键
  String get shownAuthor => displayAuthor.isNotEmpty ? displayAuthor : author;

  /// 是否有可用的阅读进度快照
  bool get hasSnapshot =>
      lastChapterIndex >= 0 || (lastChapterTitle?.isNotEmpty ?? false);

  factory ReadRecordShow.fromJson(Map<String, dynamic> json) =>
      _$ReadRecordShowFromJson(json);

  Map<String, dynamic> toJson() => _$ReadRecordShowToJson(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ReadRecordShow &&
        other.bookName == bookName &&
        other.author == author;
  }

  @override
  int get hashCode => Object.hash(bookName, author);

  ReadRecordShow copyWith({
    String? bookName,
    int? readTime,
    int? lastRead,
    String? author,
    String? lastChapterTitle,
    int? lastChapterIndex,
    int? lastChapterPos,
    String? coverUrl,
  }) {
    return ReadRecordShow(
      bookName: bookName ?? this.bookName,
      readTime: readTime ?? this.readTime,
      lastRead: lastRead ?? this.lastRead,
      author: author ?? this.author,
      lastChapterTitle: lastChapterTitle ?? this.lastChapterTitle,
      lastChapterIndex: lastChapterIndex ?? this.lastChapterIndex,
      lastChapterPos: lastChapterPos ?? this.lastChapterPos,
      coverUrl: coverUrl ?? this.coverUrl,
    );
  }
}
