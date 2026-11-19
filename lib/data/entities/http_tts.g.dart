// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'http_tts.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

HttpTTS _$HttpTTSFromJson(Map<String, dynamic> json) => HttpTTS(
  id: (json['id'] as num?)?.toInt(),
  name: json['name'] as String? ?? '',
  url: json['url'] as String? ?? '',
  contentType: json['contentType'] as String?,
  concurrentRate: json['concurrentRate'] as String? ?? '0',
  pauseDuration: (json['pauseDuration'] as num?)?.toInt() ?? 0,
  loginUrl: json['loginUrl'] as String?,
  loginUi: json['loginUi'] as String?,
  header: json['header'] as String?,
  jsLib: json['jsLib'] as String?,
  enabledCookieJar: json['enabledCookieJar'] as bool? ?? false,
  loginCheckJs: json['loginCheckJs'] as String?,
  lastUpdateTime: (json['lastUpdateTime'] as num?)?.toInt(),
)..source = json['source'];

Map<String, dynamic> _$HttpTTSToJson(HttpTTS instance) => <String, dynamic>{
  'source': instance.source,
  'id': instance.id,
  'name': instance.name,
  'url': instance.url,
  'contentType': instance.contentType,
  'concurrentRate': instance.concurrentRate,
  'pauseDuration': instance.pauseDuration,
  'loginUrl': instance.loginUrl,
  'loginUi': instance.loginUi,
  'header': instance.header,
  'jsLib': instance.jsLib,
  'enabledCookieJar': instance.enabledCookieJar,
  'loginCheckJs': instance.loginCheckJs,
  'lastUpdateTime': instance.lastUpdateTime,
};
