/// 统一 HTTP 入口：默认走 Rust 单栈，开关关闭或原生库不可用时回退 Dio
///
/// 为什么需要这层：书源规则路径（`AnalyzeUrl`）和下载已经直接走 Rust，但还有
/// 一批「旁路请求」散落在各处——远程 jsLib、RSS 源校验、书架刷新、图片另存等。
/// 它们抓的同样是那些会校验 TLS 指纹/来源的站点，用 Dio（dart:io）会被拒。
///
/// 这层的 API 与 `HttpHelper` 的常用方法保持一致（返回 [StrResponse]），
/// 所以切换调用点只需把 `HttpHelper()` 换成 `UnifiedHttp()`。
library;

import 'dart:convert';

import 'package:dio/dio.dart';

import '../../utils/log_utils.dart';
import 'http_helper.dart';
import 'http_stack_config.dart';
import 'str_response.dart';
import 'sync_http_worker.dart';

/// 统一 HTTP 入口
class UnifiedHttp {
  UnifiedHttp();

  bool get _rust => HttpStackConfig.rulesUseRust;

  /// GET
  Future<StrResponse> get(
    String url, {
    Map<String, String>? headers,
    int? timeout,
    int? callTimeout,
    bool followRedirects = true,
    String? proxy,
  }) {
    return _request(
      url,
      method: 'GET',
      headers: headers,
      timeout: timeout,
      callTimeout: callTimeout,
      followRedirects: followRedirects,
      proxy: proxy,
    );
  }

  /// POST（[body] 为表单串或原始文本，交给上层自行编码）
  Future<StrResponse> post(
    String url, {
    Map<String, String>? headers,
    String? body,
    int? timeout,
    int? callTimeout,
    bool followRedirects = true,
    String? proxy,
  }) {
    return _request(
      url,
      method: 'POST',
      headers: headers,
      body: body,
      timeout: timeout,
      callTimeout: callTimeout,
      followRedirects: followRedirects,
      proxy: proxy,
    );
  }

  /// HEAD（探活/取响应头）
  Future<StrResponse> head(
    String url, {
    Map<String, String>? headers,
    int? timeout,
    int? callTimeout,
    bool followRedirects = false,
    String? proxy,
  }) {
    return _request(
      url,
      method: 'HEAD',
      headers: headers,
      timeout: timeout,
      callTimeout: callTimeout,
      followRedirects: followRedirects,
      proxy: proxy,
    );
  }

  /// 取原始字节（图片、字体等）
  Future<List<int>?> getBytes(
    String url, {
    Map<String, String>? headers,
    int? timeout,
    String? proxy,
  }) async {
    if (!_rust) {
      final r = await HttpHelper().get(
        url,
        headers: headers,
        timeout: timeout,
        callTimeout: timeout,
        proxy: proxy,
      );
      return r.body == null ? null : utf8.encode(r.body!);
    }
    final r = await SyncHttpWorker.instance.request(
      SyncHttpRequest(
        url: url,
        headers: headers,
        timeout: timeout == null ? null : Duration(milliseconds: timeout),
        proxy: proxy,
      ),
    );
    if (r == null || r.code < 200 || r.code >= 300) return null;
    return r.bodyBytes;
  }

  /// 下载到文件（可带进度）
  ///
  /// 返回是否成功；失败原因由 [lastError] 提供。
  Future<bool> download(
    String url,
    String path, {
    Map<String, String>? headers,
    int? timeout,
    String? proxy,
    void Function(int received, int total)? onProgress,
  }) async {
    if (!_rust) {
      try {
        await HttpHelper().dio.download(
          url,
          path,
          options: Options(headers: headers),
          onReceiveProgress: onProgress,
        );
        return true;
      } catch (e) {
        _lastError = '$e';
        return false;
      }
    }
    final dl = SyncHttpWorker.instance.startDownload(
      url: url,
      path: path,
      headers: headers,
      timeout: timeout == null ? null : Duration(milliseconds: timeout),
      proxy: proxy,
      onProgress: onProgress,
    );
    final result = await dl.done;
    _lastError = result.error;
    return result.ok;
  }

  String? _lastError;

  /// 最近一次失败原因（[download] / [getBytes] 用）
  String? get lastError => _lastError;

  Future<StrResponse> _request(
    String url, {
    required String method,
    Map<String, String>? headers,
    String? body,
    int? timeout,
    int? callTimeout,
    bool followRedirects = true,
    String? proxy,
  }) async {
    if (!_rust) {
      final client = HttpHelper();
      switch (method) {
        case 'POST':
          return client.post(
            url,
            headers: headers,
            data: body,
            timeout: timeout,
            callTimeout: callTimeout,
            followRedirects: followRedirects,
            proxy: proxy,
          );
        case 'HEAD':
          return client.head(
            url,
            headers: headers,
            timeout: timeout,
            callTimeout: callTimeout,
            followRedirects: followRedirects,
            proxy: proxy,
          );
        default:
          return client.get(
            url,
            headers: headers,
            timeout: timeout,
            callTimeout: callTimeout,
            followRedirects: followRedirects,
            proxy: proxy,
          );
      }
    }

    final sw = Stopwatch()..start();
    final r = await SyncHttpWorker.instance.request(
      SyncHttpRequest(
        url: url,
        method: method,
        headers: headers,
        body: (body == null || body.isEmpty) ? null : utf8.encode(body),
        timeout: timeout == null ? null : Duration(milliseconds: timeout),
        followRedirects: followRedirects,
        proxy: proxy,
      ),
    );
    final elapsed = sw.elapsedMilliseconds;

    if (r == null) {
      final msg = SyncHttpWorker.instance.lastError ?? '请求失败';
      _lastError = msg;
      LogUtils.e('$method $url 失败: $msg', tag: 'UnifiedHttp');
      return StrResponse(
        url: url,
        body: null,
        code: 0,
        message: msg,
        callTime: elapsed,
      );
    }
    _lastError = null;
    return StrResponse.fromRust(r, callTime: elapsed, url: r.finalUrl);
  }
}

/// 便捷单例（与 `HttpHelper()` 的用法保持一致的调用体验）
UnifiedHttp unifiedHttp() => UnifiedHttp();
