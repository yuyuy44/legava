import 'package:json_annotation/json_annotation.dart';
import '../../utils/json_utils.dart';

part 'rss_read_record.g.dart';

/// RSS阅读记录实体类 - 对应原 Android 项目的 RssReadRecord.kt
@JsonSerializable()
class RssReadRecord {
  // 主键：记录标识
  @JsonKey(name: 'record', defaultValue: '')
  String record;

  // 标题
  @JsonKey(name: 'title')
  String? title;

  // 阅读时间
  @JsonKey(name: 'read_time')
  int? readTime;

  // 是否已读
  @JsonKey(name: 'read', defaultValue: true)
  bool read;

  RssReadRecord({
    this.record = '',
    this.title,
    this.readTime,
    this.read = true,
  });

  factory RssReadRecord.fromJson(Map<String, dynamic> json) => _$RssReadRecordFromJson(JsonUtils.camelToSnakeKeys(json));

  Map<String, dynamic> toJson() => _$RssReadRecordToJson(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is RssReadRecord && other.record == record;
  }

  @override
  int get hashCode => record.hashCode;

  /// 复制并修改
  RssReadRecord copyWith({
    String? record,
    String? title,
    int? readTime,
    bool? read,
  }) {
    return RssReadRecord(
      record: record ?? this.record,
      title: title ?? this.title,
      readTime: readTime ?? this.readTime,
      read: read ?? this.read,
    );
  }
}
