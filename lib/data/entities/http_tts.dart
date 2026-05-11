import 'package:json_annotation/json_annotation.dart';

part 'http_tts.g.dart';

/// HTTP TTS配置实体类 - 对应原 Android 项目的 HttpTTS.kt
@JsonSerializable()
class HttpTTS {
  // ID（主键）
  @JsonKey(name: 'id')
  int id;

  // 名称
  @JsonKey(name: 'name', defaultValue: '')
  String name;

  // URL
  @JsonKey(name: 'url', defaultValue: '')
  String url;

  // Content-Type
  @JsonKey(name: 'contentType')
  String? contentType;

  // 并发率
  @JsonKey(name: 'concurrentRate', defaultValue: '0')
  String? concurrentRate;

  // 登录URL
  @JsonKey(name: 'loginUrl')
  String? loginUrl;

  // 登录UI
  @JsonKey(name: 'loginUi')
  String? loginUi;

  // 请求头
  @JsonKey(name: 'header')
  String? header;

  // JS库
  @JsonKey(name: 'jsLib')
  String? jsLib;

  // 启用Cookie Jar
  @JsonKey(name: 'enabledCookieJar', defaultValue: false)
  bool? enabledCookieJar;

  // 登录检查JS
  @JsonKey(name: 'loginCheckJs')
  String? loginCheckJs;

  // 最后更新时间
  @JsonKey(name: 'lastUpdateTime')
  int lastUpdateTime;

  HttpTTS({
    int? id,
    this.name = '',
    this.url = '',
    this.contentType,
    this.concurrentRate = '0',
    this.loginUrl,
    this.loginUi,
    this.header,
    this.jsLib,
    this.enabledCookieJar = false,
    this.loginCheckJs,
    int? lastUpdateTime,
  }) : id = id ?? DateTime.now().millisecondsSinceEpoch,
       lastUpdateTime = lastUpdateTime ?? DateTime.now().millisecondsSinceEpoch;

  factory HttpTTS.fromJson(Map<String, dynamic> json) =>
      _$HttpTTSFromJson(json);

  Map<String, dynamic> toJson() => _$HttpTTSToJson(this);

  /// 获取标签（对应原项目 getTag）
  String getTag() {
    return name;
  }

  /// 获取键（对应原项目 getKey）
  String getKey() {
    return 'httpTts:$id';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is HttpTTS && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;

  HttpTTS copyWith({
    int? id,
    String? name,
    String? url,
    String? contentType,
    String? concurrentRate,
    String? loginUrl,
    String? loginUi,
    String? header,
    String? jsLib,
    bool? enabledCookieJar,
    String? loginCheckJs,
    int? lastUpdateTime,
  }) {
    return HttpTTS(
      id: id ?? this.id,
      name: name ?? this.name,
      url: url ?? this.url,
      contentType: contentType ?? this.contentType,
      concurrentRate: concurrentRate ?? this.concurrentRate,
      loginUrl: loginUrl ?? this.loginUrl,
      loginUi: loginUi ?? this.loginUi,
      header: header ?? this.header,
      jsLib: jsLib ?? this.jsLib,
      enabledCookieJar: enabledCookieJar ?? this.enabledCookieJar,
      loginCheckJs: loginCheckJs ?? this.loginCheckJs,
      lastUpdateTime: lastUpdateTime ?? this.lastUpdateTime,
    );
  }
}
