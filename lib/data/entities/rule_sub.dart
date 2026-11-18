import 'package:json_annotation/json_annotation.dart';
import '../../utils/json_utils.dart';

part 'rule_sub.g.dart';

/// 规则订阅实体类 - 对应原 Android 项目的 RuleSub.kt
/// 
/// 用于管理书源、订阅源等的订阅规则
@JsonSerializable()
class RuleSub {
  // 主键ID（时间戳）
  @JsonKey(name: 'id')
  int id;

  // 名称
  @JsonKey(name: 'name', defaultValue: '')
  String name;

  // URL地址
  @JsonKey(name: 'url', defaultValue: '')
  String url;

  // 类型（0: 书源, 1: 订阅源, 2: 替换规则等）
  @JsonKey(name: 'type', defaultValue: 0)
  int type;

  // 自定义排序
  @JsonKey(name: 'custom_order', defaultValue: 0)
  int customOrder;

  // 是否自动更新
  @JsonKey(name: 'auto_update', defaultValue: false)
  bool autoUpdate;

  // 更新时间
  @JsonKey(name: 'update')
  int update;

  // ===== 对齐上游 RuleSub.kt:16-24（原缺 5 字段）=====
  /// 更新间隔
  @JsonKey(name: 'update_interval', defaultValue: 0)
  int updateInterval;

  /// 静默更新：有更新时不弹导入界面
  @JsonKey(name: 'silent_update', defaultValue: false)
  bool silentUpdate;

  @JsonKey(name: 'js', defaultValue: '')
  String js;

  /// 显示规则
  @JsonKey(name: 'show_rule')
  String? showRule;

  @JsonKey(name: 'source_url', defaultValue: '')
  String sourceUrl;

  RuleSub({
    int? id,
    this.name = '',
    this.url = '',
    this.type = 0,
    this.customOrder = 0,
    this.autoUpdate = false,
    int? update,
    this.updateInterval = 0,
    this.silentUpdate = false,
    this.js = '',
    this.showRule,
    this.sourceUrl = '',
  }) : id = id ?? DateTime.now().millisecondsSinceEpoch,
       update = update ?? DateTime.now().millisecondsSinceEpoch;

  factory RuleSub.fromJson(Map<String, dynamic> json) => _$RuleSubFromJson(JsonUtils.camelToSnakeKeys(json));

  Map<String, dynamic> toJson() => _$RuleSubToJson(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is RuleSub && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;

  /// 复制并修改
  RuleSub copyWith({
    int? id,
    String? name,
    String? url,
    int? type,
    int? customOrder,
    bool? autoUpdate,
    int? update,
    int? updateInterval,
    bool? silentUpdate,
    String? js,
    String? showRule,
    String? sourceUrl,
  }) {
    return RuleSub(
      id: id ?? this.id,
      name: name ?? this.name,
      url: url ?? this.url,
      type: type ?? this.type,
      customOrder: customOrder ?? this.customOrder,
      autoUpdate: autoUpdate ?? this.autoUpdate,
      update: update ?? this.update,
      updateInterval: updateInterval ?? this.updateInterval,
      silentUpdate: silentUpdate ?? this.silentUpdate,
      js: js ?? this.js,
      showRule: showRule ?? this.showRule,
      sourceUrl: sourceUrl ?? this.sourceUrl,
    );
  }
}
