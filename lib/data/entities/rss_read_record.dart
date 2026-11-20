import 'package:json_annotation/json_annotation.dart';
import '../../utils/json_utils.dart';
import 'rss_article.dart';
import 'rss_star.dart';

part 'rss_read_record.g.dart';

/// RSS阅读记录实体类 - 对应原 Android 项目的 RssReadRecord.kt
///
/// 字段与上游 `RssReadRecord.kt:11-26` 一一对应。此前本端只有 4 个字段，
/// 导致按源筛选失效、清空误删其它源记录、记录项无法还原为文章。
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

  /// 来源订阅源 URL（上游 origin）
  @JsonKey(name: 'origin', defaultValue: '')
  String origin;

  /// 分类
  @JsonKey(name: 'sort', defaultValue: '')
  String sort;

  @JsonKey(name: 'image')
  String? image;

  /// 0 网页 / 1 图片 / 2 视频
  @JsonKey(name: 'type', defaultValue: 0)
  int type;

  /// 阅读进度
  @JsonKey(name: 'dur_pos', defaultValue: 0)
  int durPos;

  @JsonKey(name: 'pub_date')
  String? pubDate;

  RssReadRecord({
    this.record = '',
    this.title,
    this.readTime,
    this.read = true,
    this.origin = '',
    this.sort = '',
    this.image,
    this.type = 0,
    this.durPos = 0,
    this.pubDate,
  });

  factory RssReadRecord.fromJson(Map<String, dynamic> json) =>
      _$RssReadRecordFromJson(JsonUtils.camelToSnakeKeys(json));

  Map<String, dynamic> toJson() => _$RssReadRecordToJson(this);

  /// 转为收藏（对应上游 RssReadRecord.toStar()）
  RssStar toStar() => RssStar(
    origin: origin,
    sort: sort,
    title: title ?? '',
    link: record,
    image: image,
    type: type,
    durPos: durPos,
    pubDate: pubDate,
    starTime: DateTime.now().millisecondsSinceEpoch,
  );

  /// 还原为文章（对应上游 RssReadRecord.toRssArticle()）
  RssArticle toRssArticle() => RssArticle(
        title: title ?? '',
        origin: origin,
        link: record,
        sort: sort,
        image: image,
        type: type,
        durPos: durPos,
        pubDate: pubDate,
      );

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
    String? origin,
    String? sort,
    String? image,
    int? type,
    int? durPos,
    String? pubDate,
  }) {
    return RssReadRecord(
      record: record ?? this.record,
      title: title ?? this.title,
      readTime: readTime ?? this.readTime,
      read: read ?? this.read,
      origin: origin ?? this.origin,
      sort: sort ?? this.sort,
      image: image ?? this.image,
      type: type ?? this.type,
      durPos: durPos ?? this.durPos,
      pubDate: pubDate ?? this.pubDate,
    );
  }
}
