import 'package:json_annotation/json_annotation.dart';
import 'dart:convert';
import '../../constants/app_log.dart'; // AppLog
import '../../helpers/rule_big_data_help.dart'; // RuleBigDataHelp（大变量）
import '../../models/analyze_rule/rule_data_interface.dart'; // 添加 RuleDataInterface
import '../../utils/json_utils.dart';
import 'rss_star.dart';
import 'base_rss_article.dart'; // 添加 BaseRssArticle 导入

part 'rss_article.g.dart';

/// RSS文章实体类 - 对应原 Android 项目的 RssArticle.kt
///
/// 使用复合主键：origin + link
///
/// **原项目架构**: RssArticle implements BaseRssArticle (interface extends RuleDataInterface)
/// **Flutter 实现**: RssArticle with RuleDataInterface, BaseRssArticle (mixin 组合,模拟多重继承)
@JsonSerializable()
class RssArticle with RuleDataInterface, BaseRssArticle {
  // 来源（订阅源URL）- 复合主键1
  @override
  @JsonKey(name: 'origin', defaultValue: '')
  String origin;

  // 分类
  @JsonKey(name: 'sort', defaultValue: '')
  String sort;

  // 标题
  @JsonKey(name: 'title', defaultValue: '')
  String title;

  // 排序（时间戳）
  @JsonKey(name: 'order', defaultValue: 0)
  int order;

  // 链接 - 复合主键2
  @override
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

  // 类型：0网页 1图片 2视频（对齐上游 RssArticle.type）
  @JsonKey(name: 'type', defaultValue: 0)
  int type;

  // 分组
  @JsonKey(name: 'group', defaultValue: '默认分组')
  String group;

  // 是否已读
  @JsonKey(name: 'read', defaultValue: false)
  bool read;

  /// 音视频播放进度（对应上游 durPos）
  @JsonKey(name: 'dur_pos', defaultValue: 0)
  int durPos;

  // 变量（JSON字符串）
  @override
  @JsonKey(name: 'variable')
  String? variable;

  RssArticle({
    this.origin = '',
    this.sort = '',
    this.title = '',
    this.order = 0,
    this.link = '',
    this.pubDate,
    this.description,
    this.content,
    this.image,
    this.type = 0,
    this.group = '默认分组',
    this.read = false,
    this.durPos = 0,
    this.variable,
  });

  factory RssArticle.fromJson(Map<String, dynamic> json) =>
      _$RssArticleFromJson(JsonUtils.camelToSnakeKeys(json));

  Map<String, dynamic> toJson() => _$RssArticleToJson(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is RssArticle && other.origin == origin && other.link == link;
  }

  @override
  int get hashCode => link.hashCode;

  /// 转换为收藏对象
  RssStar toStar() {
    return RssStar(
      origin: origin,
      sort: sort,
      title: title,
      starTime: DateTime.now().millisecondsSinceEpoch,
      link: link,
      pubDate: pubDate,
      description: description,
      content: content,
      image: image,
      group: group,
      variable: variable,
      type: type,
      durPos: durPos,
    );
  }

  // ==================== RuleDataInterface 相关方法（对应原项目 BaseRssArticle）====================

  /// 变量映射表缓存（懒加载）
  Map<String, String>? _variableMap;

  /// 获取变量映射表（懒加载，对应原项目 variableMap）
  @override
  Map<String, String> get variableMap {
    if (_variableMap == null) {
      if (variable != null && variable!.isNotEmpty) {
        try {
          _variableMap = Map<String, String>.from(jsonDecode(variable!) as Map);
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
  /// 原项目逻辑：
  /// - value == null: 从 variableMap 和 bigVariable 中移除
  /// - value.length < 10000: 先清除 bigVariable，再存入 variableMap
  /// - value.length >= 10000: 从 variableMap 移除，存入 bigVariable
  /// 最后将 variableMap 序列化为 JSON 保存到 variable 字段
  @override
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

  /// 获取变量值（对应原项目 getVariable）
  @override
  String getVariable(String key) {
    return variableMap[key] ?? '';
  }

  /// 保存大变量（对应上游 BaseRssArticle.putBigVariable）
  ///
  /// 此前是空实现，与 RssStar 的 RuleBigDataHelp 实现不对称，
  /// 导致书源规则在文章对象上写的大变量读不回来。
  @override
  void putBigVariable(String key, String? value) {
    // 大变量写盘失败不能中断规则执行（同步 void 无法等待 initDirs）
    try {
      RuleBigDataHelp.putRssVariable(origin, link, key, value);
    } catch (e) {
      AppLog().put('RssArticle 写大变量失败', error: e);
    }
  }

  /// 获取大变量（对应上游 BaseRssArticle.getBigVariable）
  @override
  String? getBigVariable(String key) {
    try {
      return RuleBigDataHelp.getRssVariable(origin, link, key);
    } catch (e) {
      AppLog().put('RssArticle 读大变量失败', error: e);
      return null;
    }
  }

  // ==================== RuleDataInterface 实现 ====================

  String getRule() {
    // RSS文章没有规则，返回空字符串
    return '';
  }

  dynamic getSource() {
    // 返回自身作为源数据
    return this;
  }

  /// 复制并修改
  RssArticle copyWith({
    String? origin,
    String? sort,
    String? title,
    int? order,
    String? link,
    String? pubDate,
    String? description,
    String? content,
    String? image,
    String? group,
    bool? read,
    int? durPos,
    String? variable,
  }) {
    return RssArticle(
      origin: origin ?? this.origin,
      sort: sort ?? this.sort,
      title: title ?? this.title,
      order: order ?? this.order,
      link: link ?? this.link,
      pubDate: pubDate ?? this.pubDate,
      description: description ?? this.description,
      content: content ?? this.content,
      image: image ?? this.image,
      group: group ?? this.group,
      read: read ?? this.read,
      durPos: durPos ?? this.durPos,
      variable: variable ?? this.variable,
    );
  }
}
