/// Cookie管理器
///
/// 对应原项目: io.legado.app.help.http.CookieManager
///
/// 提供Cookie的解析、合并和管理功能
library;

import 'dart:io';
import 'package:flutter_inappwebview/flutter_inappwebview.dart' as inappwebview;
import '../../utils/network_utils.dart';
import '../../utils/string_extensions.dart';
import '../cache_manager.dart';
import 'cookie_store.dart';

/// Cookie管理器
class CookieManager {
  static final CookieManager _instance = CookieManager._internal();
  factory CookieManager() => _instance;
  CookieManager._internal();

  /// Cookie Jar Header 标识（对应原项目 CookieManager.cookieJarHeader）
  ///
  /// 当请求头包含此字段时，才会触发 Cookie 的加载和保存。
  static const String cookieJarHeader = 'CookieJar';

  /// CookieStore引用
  final CookieStore _store = CookieStore();

  /// 从Set-Cookie响应头解析并保存Cookie
  ///
  /// 对应原项目: CookieManager.saveCookiesFromHeaders Line 41-50
  ///
  /// ```kotlin
  /// private fun saveCookiesFromHeaders(url: HttpUrl, headers: Headers) {
  ///     val domain = NetworkUtils.getSubDomain(url.toString())
  ///     val cookies = Cookie.parseAll(url, headers)
  ///
  ///     val sessionCookie = cookies.filter { !it.persistent }.getString()
  ///     updateSessionCookie(domain, sessionCookie)
  ///
  ///     val cookieString = cookies.filter { it.persistent }.getString()
  ///     CookieStore.replaceCookie(domain, cookieString)
  /// }
  /// ```
  ///
  /// 与原项目一致地区分 session/persistent Cookie:
  /// - session Cookie (无 expires 且无 max-age,或 max-age <= 0):
  ///   通过 [updateSessionCookie] 存入内存 `${domain}_session_cookie`,应用重启后失效
  /// - persistent Cookie (有 expires 或 max-age > 0):
  ///   通过 [CookieStore.replaceCookie] 存入 `${domain}_cookie`,持久化到数据库
  ///
  /// [url] 请求URL
  /// [setCookieHeader] 单个 Set-Cookie 响应头值(每次调用处理一个 Cookie)
  void saveCookieFromResponse(String url, String setCookieHeader) {
    if (setCookieHeader.isEmpty) return;

    try {
      final domain = NetworkUtils.getSubDomain(url);

      // 解析 Cookie(对齐原项目 Cookie.parseAll,但每次只处理一个 Set-Cookie 头)
      final parsed = _parseSetCookie(setCookieHeader);
      if (parsed == null) return;

      final cookieStr = '${parsed.name}=${parsed.value}';

      // 区分 session/persistent Cookie(对齐原项目 Line 45-49)
      if (parsed.persistent) {
        // 持久 Cookie: replaceCookie 内部会合并新旧 Cookie(对齐原项目批量替换语义)
        _store.replaceCookie(domain, cookieStr);
      } else {
        // 会话 Cookie: updateSessionCookie 内部会合并(对齐原项目)
        updateSessionCookie(domain, cookieStr);
      }
    } catch (e) {
      // 解析失败，忽略
    }
  }

  /// 解析单个 Set-Cookie 头值为 [_ParsedCookie]
  ///
  /// 对应原项目 okhttp3.Cookie.parse(url, header)
  ///
  /// Set-Cookie 头格式: `name=value; Expires=...; Max-Age=...; Path=...; Domain=...; Secure; HttpOnly`
  /// 第一段是 name=value,后续是属性(以 `;` 分隔)
  _ParsedCookie? _parseSetCookie(String header) {
    final parts = header.split(';');
    if (parts.isEmpty) return null;

    // 第一部分是 name=value
    final firstPart = parts[0].trim();
    final eqIndex = firstPart.indexOf('=');
    if (eqIndex <= 0) return null;

    final name = firstPart.substring(0, eqIndex).trim();
    final value = firstPart.substring(eqIndex + 1).trim();
    if (name.isEmpty) return null;

    DateTime? expires;
    int? maxAge;

    // 解析属性(对齐原项目 okhttp3.Cookie 对 expires/max-age 的处理)
    for (var i = 1; i < parts.length; i++) {
      final attr = parts[i].trim();
      if (attr.isEmpty) continue;
      final lower = attr.toLowerCase();
      if (lower.startsWith('max-age=')) {
        maxAge = int.tryParse(attr.substring(8));
      } else if (lower.startsWith('expires=')) {
        try {
          expires = HttpDate.parse(attr.substring(8).trim());
        } catch (_) {
          // 日期解析失败,忽略(原项目 okhttp3.Cookie.parse 也会忽略无效日期)
        }
      }
    }

    return _ParsedCookie(name, value, expires: expires, maxAge: maxAge);
  }

  /// 获取指定URL的Cookie字符串
  ///
  /// [url] 请求URL
  String? getCookieForUrl(String url) {
    try {
      final domain = NetworkUtils.getSubDomain(url);
      return _store.getCookie(domain);
    } catch (e) {
      return null;
    }
  }

  /// 合并多个Cookie（对应原项目 mergeCookies -> mergeCookiesToMap + mapToCookie）
  ///
  /// 将多个 Cookie 字符串合并为一个，相同 key 的值后者覆盖前者（去重）。
  ///
  /// [cookies] Cookie列表
  String mergeCookies(List<String> cookies) {
    // 对应原项目: mergeCookiesToMap(cookies)
    final map = <String, String>{};
    for (final cookie in cookies) {
      if (cookie.isEmpty) continue;
      for (final kv in cookie.split(';')) {
        final index = kv.indexOf('=');
        if (index > 0) {
          final k = kv.substring(0, index).trim();
          final v = kv.substring(index + 1).trim();
          if (k.isNotEmpty) {
            map[k] = v;
          }
        }
      }
    }
    // 对应原项目: mapToCookie()
    return map.entries.map((e) => '${e.key}=${e.value}').join('; ');
  }

  /// 添加Cookie到请求头
  ///
  /// [headers] 现有请求头
  /// [url] 请求URL
  /// [customCookie] 自定义Cookie（可选）
  Map<String, String> addCookieToHeaders(
    Map<String, String> headers,
    String url, {
    String? customCookie,
  }) {
    final modifiedHeaders = Map<String, String>.from(headers);

    // 优先使用自定义Cookie
    if (customCookie != null && customCookie.isNotEmpty) {
      modifiedHeaders['Cookie'] = customCookie;
      return modifiedHeaders;
    }

    // 否则从CookieStore获取
    final cookie = getCookieForUrl(url);
    if (cookie != null && cookie.isNotEmpty) {
      modifiedHeaders['Cookie'] = cookie;
    }

    return modifiedHeaders;
  }

  /// 清除指定域的Cookie
  void clearCookie(String domain) {
    _store.removeCookie(domain);
  }

  /// 清除所有Cookie
  void clearAllCookies() {
    _store.clear();
  }

  /// 获取所有Cookie
  Map<String, String> getAllCookies() {
    return _store.getAllCookies();
  }

  // ==================== 补全方法（对应原项目 CookieManager.kt）====================

  /// 合并多个Cookie字符串为Map（去重）
  ///
  /// 对应原项目: CookieManager.mergeCookiesToMap Line 101-107
  ///
  /// [cookies] Cookie字符串列表（可包含null）
  ///
  /// 返回合并后的Map，后面的Cookie会覆盖前面同名的key
  Map<String, String> mergeCookiesToMap(List<String?> cookies) {
    final maps = <Map<String, String>>[];
    for (final cookie in cookies) {
      if (cookie != null) {
        maps.add(_store.cookieToMap(cookie));
      }
    }
    if (maps.isEmpty) return <String, String>{};

    final result = <String, String>{};
    for (final map in maps) {
      result.addAll(map);
    }
    return result;
  }

  /// 删除单个Cookie key
  ///
  /// 对应原项目: CookieManager.removeCookie Line 112-129
  ///
  /// [url] 请求URL
  /// [key] 要删除的Cookie key
  void removeCookie(String url, String key) {
    final domain = NetworkUtils.getSubDomain(url);

    // 从会话Cookie中删除key（对应原项目 Line 115-120）
    final sessionCookie = getSessionCookie(domain);
    if (sessionCookie != null && sessionCookie.isNotEmpty) {
      final sessionMap = _store.cookieToMap(sessionCookie);
      sessionMap.remove(key);
      final newSessionCookie = _store.mapToCookie(sessionMap);
      if (newSessionCookie != null) {
        cachePutMemory('${domain}_session_cookie', newSessionCookie);
      }
    }

    // 从非会话Cookie中删除key（对应原项目 Line 122-128）
    final cookie = getCookieNoSession(url);
    if (cookie.isNotEmpty) {
      final cookieMap = _store.cookieToMap(cookie);
      cookieMap.remove(key);
      final newCookie = _store.mapToCookie(cookieMap);
      if (newCookie != null) {
        _store.setCookie(url, newCookie);
      }
    }
  }

  /// 获取非会话Cookie
  ///
  /// 对应原项目: CookieManager.getCookieNoSession Line 131-141
  ///
  /// [url] 请求URL
  ///
  /// 返回非会话Cookie字符串，优先从CacheManager内存读取，其次从数据库读取
  String getCookieNoSession(String url) {
    final domain = NetworkUtils.getSubDomain(url);

    // 优先从CacheManager内存读取（对应原项目 Line 133）
    final cacheCookie = cacheGetFromMemory('${domain}_cookie');
    if (cacheCookie != null &&
        cacheCookie is String &&
        cacheCookie.isNotEmpty) {
      return cacheCookie;
    }

    // 从CookieStore内存读取（Flutter等效方案，对应原项目数据库回退 Line 138-139）
    // 平台限制：数据库异步读取无法在同步方法中完成，依赖 CookieStore.initFromDb() 预加载
    final storeCookie = _store.getCookieNoSessionFromMemory(domain);
    if (storeCookie.isNotEmpty) {
      return storeCookie;
    }

    return '';
  }

  /// 从CacheManager获取会话Cookie
  ///
  /// 对应原项目: CookieManager.getSessionCookie Line 81-83
  ///
  /// [domain] 域名
  ///
  /// 返回会话Cookie字符串，应用重启后失效
  String? getSessionCookie(String domain) {
    final cookie = cacheGetFromMemory('${domain}_session_cookie');
    return cookie is String ? cookie : null;
  }

  /// 更新会话Cookie
  ///
  /// 对应原项目: CookieManager.updateSessionCookie Line 85-94
  ///
  /// [domain] 域名
  /// [cookies] 新的会话Cookie字符串
  void updateSessionCookie(String domain, String cookies) {
    final sessionCookie = getSessionCookie(domain);
    if (sessionCookie == null || sessionCookie.isEmpty) {
      cachePutMemory('${domain}_session_cookie', cookies);
      return;
    }

    // 对应原项目: val ck = mergeCookies(sessionCookie, cookies) ?: return
    final cookieMap = mergeCookiesToMap([sessionCookie, cookies]);
    final ck = _store.mapToCookie(cookieMap);
    if (ck == null) return;
    cachePutMemory('${domain}_session_cookie', ck);
  }

  /// 应用Cookie到WebView
  ///
  /// 对应原项目: CookieManager.applyToWebView Line 143-151
  ///
  /// [url] 请求URL
  Future<void> applyToWebView(String url) async {
    final baseUrl = NetworkUtils.getBaseUrl(url);
    if (baseUrl == null) return;

    final cookie = _store.getCookie(url);
    if (cookie == null || cookie.isEmpty) return;

    final cookies = cookie.splitNotBlank(';');
    if (cookies.isEmpty) return;

    try {
      // flutter_inappwebview 6.x 的 CookieManager 支持 Android/iOS/Windows/macOS/Linux
      // 注意：若使用自定义 WebViewEnvironment，需在调用 instance() 时传入 webViewEnvironment 参数
      final cookieManager = inappwebview.CookieManager.instance();
      // 对应原项目 cookieManager.removeSessionCookies(null)
      await cookieManager.deleteAllCookies();

      // 对应原项目 cookies.forEach { cookieManager.setCookie(baseUrl, it) }
      final uri = Uri.parse(baseUrl);
      for (final c in cookies) {
        final parts = c.split('=');
        if (parts.length >= 2) {
          await cookieManager.setCookie(
            url: inappwebview.WebUri(baseUrl),
            name: parts[0].trim(),
            value: parts.sublist(1).join('='),
            domain: '.${uri.host}',
          );
        }
      }
    } catch (e) {
      // WebView Cookie 设置失败（原项目无日志）
    }
  }
}

/// 全局CookieManager实例
final cookieManager = CookieManager();

/// 解析后的 Cookie 数据(对应原项目 okhttp3.Cookie 的相关属性)
///
/// 仅保留 [saveCookieFromResponse] 区分 session/persistent 所需的属性:
/// - [expires]: Expires 属性(对应原项目 Cookie.expires)
/// - [maxAge]: Max-Age 属性(对应原项目 Cookie.maxAge)
class _ParsedCookie {
  final String name;
  final String value;
  final DateTime? expires;
  final int? maxAge;

  _ParsedCookie(this.name, this.value, {this.expires, this.maxAge});

  /// 是否为持久 Cookie(对应原项目 okhttp3.Cookie.persistent)
  ///
  /// 原项目 okhttp3.Cookie.persistent 实现:
  /// "if either 'expires' or 'max-age' is present, the cookie is persistent"
  ///
  /// 对齐原项目逻辑:
  /// - 有 max-age 且 > 0: 持久
  /// - 有 max-age 且 <= 0: 非持久(立即过期,视为 session)
  /// - 无 max-age 但有 expires: 持久
  /// - 都没有: 非持久(session)
  bool get persistent {
    if (maxAge != null) return maxAge! > 0;
    return expires != null;
  }
}
