/// HTTP 日志拦截器 - 对应原项目 help/http/HttpLogInterceptor.kt
///
/// 受 AppConfig.recordHttpLog 控制：开启时把每次请求/响应写入
/// [HttpLogStore]（含头体与耗时），关闭时零开销直通。
library;

import 'dart:convert'; // utf8
import 'dart:typed_data'; // Uint8List

import 'package:dio/dio.dart';

import '../../helpers/config/app_config.dart';
import 'http_log_store.dart';

/// HTTP 日志拦截器
class HttpLogInterceptor extends Interceptor {
  const HttpLogInterceptor();

  /// 是否开启录制（AppConfig 未初始化时按 false 处理，绝不抛异常）
  static bool get _enabled {
    try {
      return AppConfig.instance.recordHttpLog;
    } catch (_) {
      return false;
    }
  }

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    try {
      if (_enabled) {
        options.extra['httpLogId'] = HttpLogStore.nextId();
        options.extra['httpLogStart'] = DateTime.now().millisecondsSinceEpoch;
      }
    } catch (_) {
      // 日志失败不影响请求
    }
    handler.next(options);
  }

  @override
  void onResponse(
    Response response,
    ResponseInterceptorHandler handler,
  ) {
    try {
      _record(response.requestOptions, response);
    } catch (_) {
      // 日志失败不影响响应
    }
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    try {
      _record(err.requestOptions, null, error: err);
    } catch (_) {
      // 日志失败不影响错误传递
    }
    handler.next(err);
  }

  void _record(
    RequestOptions options,
    Response? response, {
    DioException? error,
  }) {
    if (!_enabled) return;
    final id = options.extra['httpLogId'] as int?;
    if (id == null) return;
    final start = options.extra['httpLogStart'] as int? ?? 0;
    final now = DateTime.now().millisecondsSinceEpoch;
    HttpLogStore.add(
      HttpLogRecord(
        id: id,
        time: start,
        method: options.method,
        path: _pathOf(options.uri),
        url: options.uri.toString(),
        statusCode: response?.statusCode ?? 0,
        duration: now - start,
        requestHeaders: _headersText(options.headers),
        requestBody: _bodyText(options.data),
        responseHeaders: _headersText(response?.headers.map),
        responseBody: _bodyText(response?.data),
        error: error == null
            ? null
            : (error.message ?? error.type.name),
      ),
    );
  }

  static String _pathOf(Uri uri) => uri.path;

  static String _headersText(Map<String, dynamic>? headers) {
    if (headers == null || headers.isEmpty) return '';
    return headers.entries
        .map((e) => '${e.key}: ${e.value}')
        .join('\n');
  }

  static String _bodyText(dynamic data) {
    if (data == null) return '';
    // 二进制正文（ResponseType.bytes 的常态）不能走 toString()：
    // Uint8List.toString() 会拼出 "[60, 104, ...]" 这类文本，
    // 内存占用约是正文的 4~5 倍，64 并发搜索时容易卡顿/吃内存。
    // 直接按 UTF-8 解前 4096 字节。
    if (data is Uint8List || data is List<int>) {
      final bytes = data is Uint8List
          ? data
          : Uint8List.fromList(data as List<int>);
      const maxBytes = 4096;
      final truncated = bytes.length > maxBytes;
      final clipped = truncated
          ? Uint8List.sublistView(bytes, 0, maxBytes)
          : bytes;
      final text = utf8.decode(clipped, allowMalformed: true);
      return truncated ? '$text…' : text;
    }
    final text = data is String ? data : data.toString();
    // 截断超大 body，避免内存膨胀（对应上游 body 截断策略）
    return text.length <= 4096 ? text : '${text.substring(0, 4096)}…';
  }
}
