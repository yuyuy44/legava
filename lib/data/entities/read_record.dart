import 'package:json_annotation/json_annotation.dart';

part 'read_record.g.dart';

/// 阅读记录实体类 - 对应原 Android 项目的 ReadRecord.kt
@JsonSerializable()
class ReadRecord {
  // 设备ID（联合主键）
  @JsonKey(name: 'deviceId', defaultValue: '')
  String deviceId;

  // 书名（联合主键）
  @JsonKey(name: 'bookName', defaultValue: '')
  String bookName;

  // 阅读时间（秒）
  @JsonKey(name: 'readTime', defaultValue: 0)
  int readTime;

  // 最后阅读时间（时间戳）
  @JsonKey(name: 'lastRead')
  int lastRead;

  ReadRecord({
    this.deviceId = '',
    this.bookName = '',
    this.readTime = 0,
    int? lastRead,
  }) : lastRead = lastRead ?? DateTime.now().millisecondsSinceEpoch;

  factory ReadRecord.fromJson(Map<String, dynamic> json) =>
      _$ReadRecordFromJson(json);

  Map<String, dynamic> toJson() => _$ReadRecordToJson(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ReadRecord &&
        other.deviceId == deviceId &&
        other.bookName == bookName;
  }

  @override
  int get hashCode => Object.hash(deviceId, bookName);

  ReadRecord copyWith({
    String? deviceId,
    String? bookName,
    int? readTime,
    int? lastRead,
  }) {
    return ReadRecord(
      deviceId: deviceId ?? this.deviceId,
      bookName: bookName ?? this.bookName,
      readTime: readTime ?? this.readTime,
      lastRead: lastRead ?? this.lastRead,
    );
  }
}
