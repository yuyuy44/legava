import 'package:json_annotation/json_annotation.dart';
import '../../utils/json_extensions.dart';
import '../../utils/json_utils.dart';
import 'rss_article.dart';

part 'rss_star.g.dart';

/// RSS收藏实体类 - 对应原 Android 项目的 RssStar.kt
///
/// 使用复合主键：origin + link
@JsonSerializable()
class RssStar {
  // 来源（RSS源URL）- 复合主键1
  @JsonKey(name: 'origin', defaultValue: '')
  String origin;

  // 分类
  @JsonKey(name: 'sort', defaultValue: '')
  String sort;

  // 标题
  @JsonKey(name: 'title', defaultValue: '')
  String title;

  // 收藏时间
  @JsonKey(name: 'star_time', defaultValue: 0)
  int starTime;

  // 链接 - 复合主键2
  @JsonKey(name: 'link', defaultValue: '')
  String link;

  // 发布日期
  @JsonKey(name: 'pub_date')
  String? pubDate;

  // 描述
  @JsonKey(name: 'description')
  String? description;

  // 正文内容
  @JsonKey(name: 'content')
  String? content;

  // 图片
  @JsonKey(name: 'image')
  String? image;

  // 分组
  @JsonKey(name: 'group', defaultValue: '默认分组')
  String group;

  // 变量（JSON字符串）
  @JsonKey(name: 'variable')
  String? variable;

  RssStar({
    this.origin = '',
    this.sort = '',
    this.title = '',
    this.starTime = 0,
    this.link = '',
    this.pubDate,
    this.description,
    this.content,
    this.image,
    this.group = '默认分组',
    this.variable,
  });

  factory RssStar.fromJson(Map<String, dynamic> json) =>
      _$RssStarFromJson(JsonUtils.camelToSnakeKeys(json));

  Map<String, dynamic> toJson() => _$RssStarToJson(this);

  /// 获取变量映射（懒加载，对应原项目 variableMap）
  Map<String, String> get variableMap {
    if (variable == null || variable!.isEmpty) {
      return {};
    }
    final result = JsonExtensions.parseJson(variable!);
    if (result is Map<String, dynamic>) {
      return result.map((key, value) => MapEntry(key, value.toString()));
    }
    return {};
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is RssStar && other.origin == origin && other.link == link;
  }

  @override
  int get hashCode => Object.hash(origin, link);

  /// 转换为RSS文章对象
  RssArticle toRssArticle() {
    return RssArticle(
      origin: origin,
      sort: sort,
      title: title,
      link: link,
      pubDate: pubDate,
      description: description,
      content: content,
      image: image,
      group: group,
      variable: variable,
    );
  }

  /// 复制并修改
  RssStar copyWith({
    String? origin,
    String? sort,
    String? title,
    int? starTime,
    String? link,
    String? pubDate,
    String? description,
    String? content,
    String? image,
    String? group,
    String? variable,
  }) {
    return RssStar(
      origin: origin ?? this.origin,
      sort: sort ?? this.sort,
      title: title ?? this.title,
      starTime: starTime ?? this.starTime,
      link: link ?? this.link,
      pubDate: pubDate ?? this.pubDate,
      description: description ?? this.description,
      content: content ?? this.content,
      image: image ?? this.image,
      group: group ?? this.group,
      variable: variable ?? this.variable,
    );
  }
}
