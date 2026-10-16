// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'auto_task_rule.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AutoTaskRule _$AutoTaskRuleFromJson(Map<String, dynamic> json) => AutoTaskRule(
  id: json['id'] as String?,
  name: json['name'] as String? ?? '',
  enable: json['enable'] as bool? ?? true,
  cron: json['cron'] as String? ?? '*/30 * * * *',
  loginUrl: json['login_url'] as String?,
  loginUi: json['login_ui'] as String?,
  loginCheckJs: json['login_check_js'] as String?,
  comment: json['comment'] as String?,
  script: json['script'] as String? ?? '',
  header: json['header'] as String?,
  jsLib: json['js_lib'] as String?,
  concurrentRate: json['concurrent_rate'] as String?,
  enabledCookieJar: json['enabled_cookie_jar'] as bool? ?? true,
  customOrder: (json['custom_order'] as num?)?.toInt() ?? 0,
  lastRunAt: (json['last_run_at'] as num?)?.toInt() ?? 0,
  lastResult: json['last_result'] as String?,
  lastError: json['last_error'] as String?,
  lastLog: json['last_log'] as String?,
);

Map<String, dynamic> _$AutoTaskRuleToJson(AutoTaskRule instance) =>
    <String, dynamic>{
      'id': instance.id,
      'name': instance.name,
      'enable': instance.enable,
      'cron': instance.cron,
      'login_url': instance.loginUrl,
      'login_ui': instance.loginUi,
      'login_check_js': instance.loginCheckJs,
      'comment': instance.comment,
      'script': instance.script,
      'header': instance.header,
      'js_lib': instance.jsLib,
      'concurrent_rate': instance.concurrentRate,
      'enabled_cookie_jar': instance.enabledCookieJar,
      'custom_order': instance.customOrder,
      'last_run_at': instance.lastRunAt,
      'last_result': instance.lastResult,
      'last_error': instance.lastError,
      'last_log': instance.lastLog,
    };
