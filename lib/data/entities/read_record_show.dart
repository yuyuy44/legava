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

  ReadRecordShow({
    this.bookName = '',
    this.readTime = 0,
    this.lastRead = 0,
  });

  factory ReadRecordShow.fromJson(Map<String, dynamic> json) =>
      _$ReadRecordShowFromJson(json);
  
  Map<String, dynamic> toJson() => _$ReadRecordShowToJson(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ReadRecordShow && other.bookName == bookName;
  }

  @override
  int get hashCode => bookName.hashCode;

  ReadRecordShow copyWith({
    String? bookName,
    int? readTime,
    int? lastRead,
  }) {
    return ReadRecordShow(
      bookName: bookName ?? this.bookName,
      readTime: readTime ?? this.readTime,
      lastRead: lastRead ?? this.lastRead,
    );
  }
}
