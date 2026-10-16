import 'dart:math';

import 'package:json_annotation/json_annotation.dart';

import '../../utils/json_utils.dart';

part 'auto_task_rule.g.dart';

/// 定时任务规则实体类 - 对应原 Android 项目的 AutoTaskRule.kt
///
/// 持久化定时任务（上游 2026/09）：五段 Cron + 动作脚本。
/// script 两种形态：
/// - 内联 JSON 动作：`({"type":"refreshToc","bookUrl":"..."})`
/// - JavaScript：`@js:...` 或 `<js>...</js>` 包裹
@JsonSerializable()
class AutoTaskRule {
  /// 任务 ID（主键，UUID）
  @JsonKey(name: 'id')
  String id;

  /// 名称
  @JsonKey(name: 'name', defaultValue: '')
  String name;

  /// 是否启用
  @JsonKey(name: 'enable', defaultValue: true)
  bool enable;

  /// 五段 Cron 表达式（默认每 30 分钟）
  @JsonKey(name: 'cron', defaultValue: '*/30 * * * *')
  String? cron;

  /// 登录 URL
  @JsonKey(name: 'login_url')
  String? loginUrl;

  /// 登录 UI
  @JsonKey(name: 'login_ui')
  String? loginUi;

  /// 登录检查 JS
  @JsonKey(name: 'login_check_js')
  String? loginCheckJs;

  /// 注释
  @JsonKey(name: 'comment')
  String? comment;

  /// 动作脚本
  @JsonKey(name: 'script', defaultValue: '')
  String script;

  /// 请求头
  @JsonKey(name: 'header')
  String? header;

  /// JS 库
  @JsonKey(name: 'js_lib')
  String? jsLib;

  /// 并发率
  @JsonKey(name: 'concurrent_rate')
  String? concurrentRate;

  /// 是否启用 Cookie Jar
  @JsonKey(name: 'enabled_cookie_jar', defaultValue: true)
  bool enabledCookieJar;

  /// 自定义排序
  @JsonKey(name: 'custom_order', defaultValue: 0)
  int customOrder;

  /// 上次运行时间（毫秒时间戳）
  @JsonKey(name: 'last_run_at', defaultValue: 0)
  int lastRunAt;

  /// 上次运行结果摘要
  @JsonKey(name: 'last_result')
  String? lastResult;

  /// 上次错误
  @JsonKey(name: 'last_error')
  String? lastError;

  /// 上次日志
  @JsonKey(name: 'last_log')
  String? lastLog;

  static const String defaultCron = '*/30 * * * *';

  AutoTaskRule({
    String? id,
    this.name = '',
    this.enable = true,
    this.cron = defaultCron,
    this.loginUrl,
    this.loginUi,
    this.loginCheckJs,
    this.comment,
    this.script = '',
    this.header,
    this.jsLib,
    this.concurrentRate,
    this.enabledCookieJar = true,
    this.customOrder = 0,
    this.lastRunAt = 0,
    this.lastResult,
    this.lastError,
    this.lastLog,
  }) : id = id ?? _newId();

  /// 生成任务 ID（时间戳 + 随机位；对应上游 UUID 的惟一性用途）
  static String _newId() {
    final random = Random();
    final suffix = random.nextInt(0xFFFF).toRadixString(16).padLeft(4, '0');
    return '${DateTime.now().millisecondsSinceEpoch}$suffix';
  }

  factory AutoTaskRule.fromJson(Map<String, dynamic> json) =>
      _$AutoTaskRuleFromJson(JsonUtils.camelToSnakeKeys(json));

  Map<String, dynamic> toJson() => _$AutoTaskRuleToJson(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AutoTaskRule && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;

  /// 复制并修改
  AutoTaskRule copyWith({
    String? id,
    String? name,
    bool? enable,
    String? cron,
    String? loginUrl,
    String? loginUi,
    String? loginCheckJs,
    String? comment,
    String? script,
    String? header,
    String? jsLib,
    String? concurrentRate,
    bool? enabledCookieJar,
    int? customOrder,
    int? lastRunAt,
    String? lastResult,
    String? lastError,
    String? lastLog,
  }) {
    return AutoTaskRule(
      id: id ?? this.id,
      name: name ?? this.name,
      enable: enable ?? this.enable,
      cron: cron ?? this.cron,
      loginUrl: loginUrl ?? this.loginUrl,
      loginUi: loginUi ?? this.loginUi,
      loginCheckJs: loginCheckJs ?? this.loginCheckJs,
      comment: comment ?? this.comment,
      script: script ?? this.script,
      header: header ?? this.header,
      jsLib: jsLib ?? this.jsLib,
      concurrentRate: concurrentRate ?? this.concurrentRate,
      enabledCookieJar: enabledCookieJar ?? this.enabledCookieJar,
      customOrder: customOrder ?? this.customOrder,
      lastRunAt: lastRunAt ?? this.lastRunAt,
      lastResult: lastResult ?? this.lastResult,
      lastError: lastError ?? this.lastError,
      lastLog: lastLog ?? this.lastLog,
    );
  }

  /// 深比较（对应原项目 data class equals）
  bool equal(AutoTaskRule other) {
    return id == other.id &&
        name == other.name &&
        enable == other.enable &&
        (cron ?? '') == (other.cron ?? '') &&
        (loginUrl ?? '') == (other.loginUrl ?? '') &&
        (loginUi ?? '') == (other.loginUi ?? '') &&
        (loginCheckJs ?? '') == (other.loginCheckJs ?? '') &&
        (comment ?? '') == (other.comment ?? '') &&
        script == other.script &&
        (header ?? '') == (other.header ?? '') &&
        (jsLib ?? '') == (other.jsLib ?? '') &&
        (concurrentRate ?? '') == (other.concurrentRate ?? '') &&
        enabledCookieJar == other.enabledCookieJar &&
        customOrder == other.customOrder;
  }
}
