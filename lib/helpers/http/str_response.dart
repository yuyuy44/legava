/// HTTP 响应类 - 对应原 Android 项目的 StrResponse.kt
///
/// 封装 HTTP 请求的响应信息，支持 http 和 Dio 两种客户端
library;

import 'dart:convert'; // utf8
import 'dart:typed_data'; // Uint8List

import 'package:dio/dio.dart';
import 'package:http/http.dart' as http;

/// HTTP 响应
class StrResponse {
  /// Dio 原始响应（如果使用 Dio）
  final Response? dioResponse;

  /// http 原始响应（如果使用 http 包）
  final http.Response? httpResponse;

  /// 响应体（字符串）
  final String? body;

  /// 错误响应体
  final String? errorBody;

  /// 最终 URL（处理重定向后）
  final String url;

  /// 状态码
  final int code;

  /// 状态消息
  final String message;

  /// 请求耗时（毫秒）
  ///
  /// 对应上游 `StrResponse.callTime()`：成功时为耗时毫秒数，错误时为
  /// -1..-7 的错误码。本端目前只记录实际耗时，错误响应为 0。
  final int callTime;

  StrResponse({
    this.dioResponse,
    this.httpResponse,
    this.body,
    this.errorBody,
    required this.url,
    required this.code,
    required this.message,
    this.callTime = 0,
  });

  /// 转为注入 JS 的 bindings 结构
  ///
  /// 原项目（Rhino）把响应对象直接放入 bindings，规则普遍通过 `result.body`
  /// 访问响应体。这里提供等价的字段，供 AnalyzeRule 注入为 JS 对象，
  /// 否则 `result.body` 会取到 undefined。
  Map<String, dynamic> toJsonBindings() => {
    'body': body,
    'errorBody': errorBody,
    'url': url,
    'code': code,
    'message': message,
    'headers': headers,
    'callTime': callTime,
  };

  /// 从 Dio Response 创建
  factory StrResponse.fromDioResponse(Response response, {int callTime = 0}) {
    final data = response.data;
    String? body;
    if (data is String) {
      body = data;
    } else if (data is Uint8List) {
      // 解压拦截器（DecompressInterceptor）解压后 response.data 为 Uint8List
      // 需要正确解码为字符串，否则 Uint8List.toString() 会返回 "[60, 104, ...]"
      body = utf8.decode(data, allowMalformed: true);
    } else if (data is List<int>) {
      body = utf8.decode(Uint8List.fromList(data), allowMalformed: true);
    } else if (data != null) {
      body = data.toString();
    }
    return StrResponse(
      dioResponse: response,
      body: body,
      url: response.realUri.toString(),
      code: response.statusCode ?? 0,
      message: response.statusMessage ?? '',
      callTime: callTime,
    );
  }

  /// 从 http.Response 创建
  factory StrResponse.fromHttpResponse(
    http.Response response, {
    int callTime = 0,
  }) {
    return StrResponse(
      httpResponse: response,
      body: response.body,
      url: response.request?.url.toString() ?? '',
      code: response.statusCode,
      message: response.reasonPhrase ?? '',
      callTime: callTime,
    );
  }

  /// 创建错误响应
  factory StrResponse.error({required String url, required String error}) {
    return StrResponse(
      body: '',
      errorBody: error,
      url: url,
      code: 0,
      message: error,
    );
  }

  /// 获取响应头
  Map<String, String> get headers {
    if (dioResponse != null) {
      return dioResponse!.headers.map.map((k, v) => MapEntry(k, v.join(',')));
    } else if (httpResponse != null) {
      return httpResponse!.headers;
    }
    return {};
  }

  /// 是否成功（2xx）
  bool get isSuccessful => code >= 200 && code < 300;

  /// 获取内容类型
  String? get contentType => headers['content-type'];

  @override
  String toString() {
    return 'StrResponse{code: $code, url: $url}';
  }
}
