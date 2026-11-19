import 'dart:convert';
import 'package:json_annotation/json_annotation.dart';
import '../../helpers/rule_big_data_help.dart';
import '../../utils/json_extensions.dart';
import '../../utils/json_utils.dart';
import 'rss_article.dart';
import 'rss_read_record.dart';

part 'rss_star.g.dart';

/// RSS收藏实体类 - 对应原 Android 项目的 RssStar.kt
///
/// 使用复合主键：origin + link
///
/// **原项目架构**: RssStar implements BaseRssArticle (interface extends RuleDataInterface)
/// **Flutter 实现**: RssStar 未使用 mixin 继承，直接实现 putVariable 等方法
/// （与 RssArticle 的实现保持一致，putBigVariable/getBigVariable 使用 RuleBigDataHelp）
@JsonSerializable()
class RssStar {
  // 来源（订阅源URL）- 复合主键1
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

  /// 0 网页 / 1 图片 / 2 视频（对齐上游 RssStar.kt:28-33）
  @JsonKey(name: 'type', defaultValue: 0)
  int type;

  /// 阅读进度
  @JsonKey(name: 'dur_pos', defaultValue: 0)
  int durPos;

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
    this.type = 0,
    this.durPos = 0,
  });

  factory RssStar.fromJson(Map<String, dynamic> json) =>
      _$RssStarFromJson(JsonUtils.camelToSnakeKeys(json));

  Map<String, dynamic> toJson() => _$RssStarToJson(this);

  /// 转换为阅读记录（对应上游 RssStar.toRecord()）
  RssReadRecord toRecord() => RssReadRecord(
        record: link,
        title: title,
        readTime: DateTime.now().millisecondsSinceEpoch,
        origin: origin,
        sort: sort,
        image: image,
        type: type,
        durPos: durPos,
        pubDate: pubDate,
      );

  /// 变量映射表缓存（懒加载，对应原项目 variableMap by lazy）
  Map<String, String>? _variableMap;

  /// 获取变量映射表（懒加载，对应原项目 variableMap）
  ///
  /// 与 RssArticle 实现保持一致：使用缓存返回可变 Map，供 putVariable 修改
  Map<String, String> get variableMap {
    if (_variableMap == null) {
      if (variable != null && variable!.isNotEmpty) {
        try {
          final result = JsonExtensions.parseJson(variable!);
          if (result is Map<String, dynamic>) {
            _variableMap = result.map((key, value) => MapEntry(key, value.toString()));
          } else {
            _variableMap = {};
          }
        } catch (e) {
          _variableMap = {};
        }
      } else {
        _variableMap = {};
      }
    }
    return _variableMap!;
  }

  /// 保存变量（对应原项目 BaseRssArticle.putVariable）
  ///
  /// 原项目逻辑（RuleDataInterface.putVariable）：
  /// - value == null: 从 variableMap 和 bigVariable 中移除
  /// - value.length < 10000: 先清除 bigVariable，再存入 variableMap
  /// - value.length >= 10000: 从 variableMap 移除，存入 bigVariable
  /// 最后将 variableMap 序列化为 JSON 保存到 variable 字段（对应原项目 variable = GSON.toJson(variableMap)）
  ///
  /// 与 RssArticle 的实现保持一致
  bool putVariable(String key, String? value) {
    final keyExist = variableMap.containsKey(key);

    if (value == null) {
      // 值为null，删除变量（对应原项目 super.putVariable 删除逻辑）
      variableMap.remove(key);
      putBigVariable(key, null);
    } else if (value.length < 10000) {
      // 先清除 bigVariable，再存入 variableMap（对应原项目 RuleDataInterface.putVariable）
      putBigVariable(key, null);
      variableMap[key] = value;
    } else {
      // 大变量存入 bigVariable（对应原项目 RuleDataInterface.putVariable）
      variableMap.remove(key);
      putBigVariable(key, value);
    }

    // 更新 variable 字段（对应原项目 BaseRssArticle: variable = GSON.toJson(variableMap)）
    variable = variableMap.isEmpty ? null : jsonEncode(variableMap);

    return keyExist;
  }

  /// 保存大变量（对应原项目 BaseRssArticle.putBigVariable）
  ///
  /// 使用 RuleBigDataHelp 存储到文件系统，与原项目逻辑一致
  void putBigVariable(String key, String? value) {
    RuleBigDataHelp.putRssVariable(origin, link, key, value);
  }

  /// 获取大变量（对应原项目 BaseRssArticle.getBigVariable）
  ///
  /// 从 RuleBigDataHelp 读取，与原项目逻辑一致
  String? getBigVariable(String key) {
    return RuleBigDataHelp.getRssVariable(origin, link, key);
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
      // 上游 RssStar.kt:43-56：视频类型与进度必须带上，
      // 否则收藏页打开视频文章会丢类型、无法续播
      type: type,
      durPos: durPos,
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
    int? type,
    int? durPos,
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
      type: type ?? this.type,
      durPos: durPos ?? this.durPos,
    );
  }
}
