/// HTTP Cookie 拦截器 - 对齐原项目 CookieManager + HttpHelper.cookieJar
library;

import 'package:dio/dio.dart';
import 'package:legava/helpers/cache_manager.dart';
import 'package:legava/helpers/http/cookie_manager.dart';
import 'package:legava/helpers/http/cookie_store.dart';
import 'package:legava/utils/network_utils.dart';

/// 请求启用 CookieJar 的标记（RequestOptions.extra key）
const String cookieJarEnabledExtraKey = 'legado_cookie_jar';

/// 请求时合并 CookieStore / 会话 Cookie；响应时写入域级 Cookie
///
/// 对应原项目 HttpHelper.kt 中的 network interceptor：
/// 仅当请求头包含 `cookieJarHeader`（"CookieJar"）时才加载/保存 Cookie，
/// 并在加载后移除该请求头。
InterceptorsWrapper createHttpCookieInterceptor() {
  return InterceptorsWrapper(
    onRequest: (options, handler) {
      // 对应原项目: if (request.header(cookieJarHeader) != null)
      if (options.headers.containsKey(CookieManager.cookieJarHeader)) {
        // 关键：onRequest 里会把该 header 删掉，而 onResponse 看到的是
        // **同一个** RequestOptions。若仍在响应阶段检查 header，判据恒为
        // false —— Set-Cookie 永远不会写入 `${domain}_cookieJar`，
        // 「保存 Cookie（登录态）」整条链路失效。故先用 extra 记下标记。
        options.extra[cookieJarEnabledExtraKey] = true;
        _applyRequestCookies(options);
        // 对应原项目: request.removeHeader(cookieJarHeader)
        options.headers.remove(CookieManager.cookieJarHeader);
      }
      handler.next(options);
    },
    onResponse: (response, handler) {
      // 对应原项目: 仅当请求包含 cookieJarHeader 时才保存响应 Cookie
      if (response.requestOptions.extra[cookieJarEnabledExtraKey] == true) {
        _saveResponseCookies(response);
      }
      handler.next(response);
    },
  );
}

void _applyRequestCookies(RequestOptions options) {
  final url = options.uri.toString();
  final domain = NetworkUtils.getSubDomain(url);

  final stored = cookieStore.getCookie(domain);
  final session =
      globalCacheManager.getFromMemory('${domain}_session_cookie') as String?;
  final jarMemory =
      globalCacheManager.getFromMemory('${domain}_cookieJar') as String?;

  final parts = <String>[];
  if (stored != null && stored.isNotEmpty) parts.add(stored);
  if (session != null && session.isNotEmpty) parts.add(session);
  if (jarMemory != null && jarMemory.isNotEmpty) parts.add(jarMemory);

  final existing = options.headers['Cookie']?.toString();
  if (existing != null && existing.isNotEmpty) {
    parts.insert(0, existing);
  }

  if (parts.isEmpty) return;

  final merged = cookieManager.mergeCookies(parts);
  if (merged.isNotEmpty) {
    options.headers['Cookie'] = merged;
  }
}

void _saveResponseCookies(Response<dynamic> response) {
  final url = response.requestOptions.uri.toString();
  final domain = NetworkUtils.getSubDomain(url);
  final setCookieHeaders = _collectSetCookieHeaders(response.headers.map);

  if (setCookieHeaders.isEmpty) return;

  final cookieBuilder = StringBuffer();
  for (var i = 0; i < setCookieHeaders.length; i++) {
    if (i > 0) cookieBuilder.write(';');
    final header = setCookieHeaders[i];
    cookieManager.saveCookieFromResponse(url, header);
    final nameValue = header.split(';').first.trim();
    if (nameValue.contains('=')) {
      cookieBuilder.write(nameValue);
    }
  }

  final cookieStr = cookieBuilder.toString();
  if (cookieStr.isNotEmpty) {
    globalCacheManager.putMemory('${domain}_cookieJar', cookieStr);
  }
}

List<String> _collectSetCookieHeaders(Map<String, List<String>> headers) {
  final result = <String>[];
  for (final entry in headers.entries) {
    if (entry.key.toLowerCase() == 'set-cookie') {
      result.addAll(entry.value);
    }
  }
  return result;
}
