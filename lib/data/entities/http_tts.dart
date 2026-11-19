import 'package:legava/generated/i18n_keys.dart';
import 'dart:convert';
import 'package:json_annotation/json_annotation.dart';
import 'package:legava/utils/app_i18n.dart';

import '../../helpers/js_extensions.dart'; // JsExtensions
import '../../utils/result.dart'; // Result
import 'base_source.dart'; // BaseSource

part 'http_tts.g.dart';

/// HTTP TTS配置实体类 - 对应原 Android 项目的 HttpTTS.kt
///
/// **原项目架构**: HttpTTS implements BaseSource (interface extends JsExtensions)
/// **Flutter 实现**: HttpTTS with JsExtensions, BaseSource (mixin 组合,模拟多重继承)
@JsonSerializable()
class HttpTTS with JsExtensions, BaseSource {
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
  @override
  @JsonKey(name: 'concurrentRate', defaultValue: '0')
  String? concurrentRate;

  /// 引擎级段落间隔毫秒（对应上游 HttpTTS.pauseDuration）
  /// 0 表示用全局 readAloudParagraphInterval，非 0 时覆盖全局值，
  /// 让不同 TTS 引擎可配置各自的停顿节奏。
  @JsonKey(name: 'pauseDuration', defaultValue: 0)
  int pauseDuration;

  // 登录URL
  @override
  @JsonKey(name: 'loginUrl')
  String? loginUrl;

  // 登录UI
  @override
  @JsonKey(name: 'loginUi')
  String? loginUi;

  // 请求头
  @override
  @JsonKey(name: 'header')
  String? header;

  // JS库
  @override
  @JsonKey(name: 'jsLib')
  String? jsLib;

  // 启用Cookie Jar
  @override
  @JsonKey(name: 'enabledCookieJar', defaultValue: false)
  bool enabledCookieJar;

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
    this.pauseDuration = 0,
    this.loginUrl,
    this.loginUi,
    this.header,
    this.jsLib,
    this.enabledCookieJar = false,
    this.loginCheckJs,
    int? lastUpdateTime,
  }) : id = id ?? DateTime.now().millisecondsSinceEpoch,
       lastUpdateTime = lastUpdateTime ?? DateTime.now().millisecondsSinceEpoch;

  factory HttpTTS.fromJson(Map<String, dynamic> json) {
    // loginUi 可能是 List（原项目兼容处理：List→JSON字符串）
    if (json['loginUi'] is List) {
      json = Map<String, dynamic>.from(json);
      json['loginUi'] = jsonEncode(json['loginUi']);
    }
    return _$HttpTTSFromJson(json);
  }

  Map<String, dynamic> toJson() => _$HttpTTSToJson(this);

  /// 从 JSON 文档创建 HttpTTS（对应原项目 companion.fromJsonDoc）
  ///
  /// 原项目使用 JsonPath DocumentContext 读取字段，
  /// Flutter 使用 `Map<String, dynamic>` 直接读取，效果一致。
  ///
  /// [doc] JSON 文档（Map 形式）
  /// 返回：解析结果，成功包含 HttpTTS，失败包含错误信息
  static Result<HttpTTS> fromJsonDoc(Map<String, dynamic> doc) {
    try {
      return Result.success(HttpTTS.fromJson(doc));
    } catch (e) {
      return Result.error(I18nFmt.httpTtsFromJsonDocFailed(e));
    }
  }

  /// 从 JSON 字符串创建 HttpTTS（对应原项目 companion.fromJson）
  ///
  /// [json] JSON 字符串
  /// 返回：解析结果，成功包含 HttpTTS，失败包含错误信息
  static Result<HttpTTS> fromJsonString(String json) {
    try {
      final decoded = jsonDecode(json);
      if (decoded is! Map<String, dynamic>) {
        return Result.error(AppI18n.t('http_tts_not_object'));
      }
      return fromJsonDoc(decoded);
    } catch (e) {
      return Result.error(I18nFmt.httpTtsFromStringFailed(e));
    }
  }

  /// 从 JSON 数组字符串创建 HttpTTS 列表（对应原项目 companion.fromJsonArray）
  ///
  /// [jsonArray] JSON 数组字符串
  /// 返回：解析结果，成功包含 HttpTTS 列表，失败包含错误信息
  static Result<List<HttpTTS>> fromJsonArrayString(String jsonArray) {
    try {
      final decoded = jsonDecode(jsonArray);
      if (decoded is! List) {
        return Result.error(AppI18n.t('http_tts_not_array'));
      }
      final sources = <HttpTTS>[];
      for (final item in decoded) {
        if (item is Map<String, dynamic>) {
          final result = fromJsonDoc(item);
          sources.add(result.getOrThrow());
        } else {
          return Result.error(AppI18n.t('http_tts_element_not_object'));
        }
      }
      return Result.success(sources);
    } catch (e) {
      return Result.error(I18nFmt.httpTtsFromArrayFailed(e));
    }
  }

  /// 获取标签（对应原项目 getTag）
  @override
  String getTag() {
    return name;
  }

  /// 获取键（对应原项目 getKey）
  @override
  String getKey() {
    return 'httpTTS:$id';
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
    int? pauseDuration,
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
      pauseDuration: pauseDuration ?? this.pauseDuration,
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
