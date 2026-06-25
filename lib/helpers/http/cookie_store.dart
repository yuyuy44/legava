/// Cookie存储管理
///
/// 对应原项目: io.legado.app.help.http.CookieStore
///
/// 提供域级别的Cookie存储和检索，同时持久化到数据库
library;

import 'dart:math';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/cookie.dart' as cookie_entity;
import 'package:legado_flutter/constants/app_log.dart';
import 'package:legado_flutter/utils/network_utils.dart';
import '../cache_manager.dart';
import 'cookie_manager.dart';

/// Cookie存储器（单例）
class CookieStore {
  static final CookieStore _instance = CookieStore._internal();
  factory CookieStore() => _instance;
  CookieStore._internal();

  /// Cookie存储 `Map<domain, cookie>`
  final Map<String, String> _cookieMap = {};

  /// 最后更新时间 `Map<domain, timestamp>`
  final Map<String, int> _lastUpdateMap = {};

  /// 是否已从数据库初始化
  bool _initialized = false;

  /// 随机数生成器（用于4096长度限制时随机删除key）
  final _random = Random();

  /// 从数据库加载所有Cookie到内存（对应原项目启动时加载）
  Future<void> initFromDb() async {
    if (_initialized) return;
    _initialized = true;
    try {
      final cookies = await appDb.cookieDao.getOkHttpCookies();
      for (final cookie in cookies) {
        _cookieMap[cookie.url] = cookie.cookie;
        _lastUpdateMap[cookie.url] = 0;
      }
    } catch (e) {
      // 初始化加载Cookie失败（原项目无日志）
    }
  }

  /// 保存Cookie（对应原项目 setCookie）
  ///
  /// 同时保存到内存和数据库
  ///
  /// 注意: 原项目 cookie 参数为 nullable，null 时存储空字符串。
  void setCookie(String key, String cookie) {
    if (key.isEmpty) return;

    final domain = NetworkUtils.getSubDomain(key);

    _cookieMap[domain] = cookie;
    _lastUpdateMap[domain] = DateTime.now().millisecondsSinceEpoch;

    // 对应原项目 CacheManager.putMemory("${domain}_cookie", cookie)
    cachePutMemory('${domain}_cookie', cookie);

    // 持久化到数据库（对应原项目 appDb.cookieDao.insert）
    _persistCookie(domain, cookie);
  }

  /// 异步持久化Cookie到数据库
  Future<void> _persistCookie(String domain, String cookie) async {
    try {
      await appDb.cookieDao.insertCookie(
        cookie: cookie_entity.Cookie(url: domain, cookie: cookie),
      );
    } catch (e) {
      // 对应原项目 AppLog.put("保存Cookie失败\n$e", e)
      AppLog().put('保存Cookie失败\n$e', error: e);
    }
  }

  /// 替换Cookie（合并新旧Cookie）- 对应原项目 CookieStore.replaceCookie
  ///
  /// [key] 键（通常是书源的 getKey()）
  /// [cookie] 新的 Cookie 字符串
  ///
  /// 如果旧 Cookie 不存在，直接设置；否则合并新旧 Cookie
  void replaceCookie(String key, String cookie) {
    if (key.isEmpty || cookie.isEmpty) return;

    // 对应原项目: val oldCookie = getCookieNoSession(url)
    final oldCookie = cookieManager.getCookieNoSession(key);
    if (oldCookie.isEmpty) {
      // 旧 Cookie 不存在，直接设置
      setCookie(key, cookie);
    } else {
      // 合并新旧 Cookie
      final cookieMap = cookieToMap(oldCookie);
      cookieMap.addAll(cookieToMap(cookie));
      final newCookie = mapToCookie(cookieMap);
      if (newCookie != null) {
        setCookie(key, newCookie);
      }
    }
  }

  /// 将 Cookie 字符串转换为 Map - 对应原项目 CookieStore.cookieToMap
  Map<String, String> cookieToMap(String cookie) {
    final cookieMap = <String, String>{};
    if (cookie.isEmpty) return cookieMap;

    final pairArray = cookie.split(';').where((s) => s.isNotEmpty).toList();
    for (final pair in pairArray) {
      final pairs = pair.split('=').take(2).where((s) => s.isNotEmpty).toList();
      if (pairs.length <= 1) continue;

      final key = pairs[0].trim();
      final value = pairs[1].trim();
      // 对应原项目: if (value.isNotBlank() || value.trim() == "null")
      // isNotBlank 排除纯空白字符串
      if (value.trim().isNotEmpty || value == 'null') {
        cookieMap[key] = value;
      }
    }
    return cookieMap;
  }

  /// 将 Map 转换为 Cookie 字符串 - 对应原项目 CookieStore.mapToCookie
  String? mapToCookie(Map<String, String>? cookieMap) {
    if (cookieMap == null || cookieMap.isEmpty) return null;

    final builder = StringBuffer();
    cookieMap.keys.toList().asMap().forEach((index, key) {
      if (index > 0) builder.write('; ');
      builder.write('$key=${cookieMap[key]}');
    });
    return builder.toString();
  }

  /// 获取非会话Cookie（仅从内存，不含会话Cookie）
  ///
  /// 供 CookieManager.getCookieNoSession 调用，作为 CacheManager 内存的 Flutter 等效方案
  String getCookieNoSessionFromMemory(String domain) {
    return _cookieMap[domain] ?? '';
  }

  /// 获取Cookie（对应原项目 getCookie Line 54-70）
  ///
  /// 合并非会话Cookie和会话Cookie，并应用4096长度限制
  ///
  /// [key] 键（URL或域名）
  ///
  /// 返回合并后的Cookie字符串，超长时会随机删除key
  String? getCookie(String key) {
    final domain = NetworkUtils.getSubDomain(key);

    // 对应原项目 Line 57: val cookie = getCookieNoSession(url)
    final cookie = cookieManager.getCookieNoSession(key);
    // 对应原项目 Line 58: val sessionCookie = CookieManager.getSessionCookie(domain)
    final sessionCookie = cookieManager.getSessionCookie(domain);

    // 对应原项目 Line 60: val cookieMap = mergeCookiesToMap(cookie, sessionCookie)
    final cookieMap = cookieManager.mergeCookiesToMap([cookie, sessionCookie]);

    // 对应原项目 Line 62: var ck = mapToCookie(cookieMap) ?: ""
    var ck = mapToCookie(cookieMap) ?? '';

    // 对应原项目 Line 63-68: while (ck.length > 4096) { ... }
    while (ck.length > 4096) {
      if (cookieMap.isEmpty) break;
      final keys = cookieMap.keys.toList();
      final removeKey = keys[_random.nextInt(keys.length)];
      // 对应原项目 Line 65: CookieManager.removeCookie(url, removeKey)
      cookieManager.removeCookie(key, removeKey);
      cookieMap.remove(removeKey);
      ck = mapToCookie(cookieMap) ?? '';
    }

    return ck;
  }

  /// 获取单个Cookie值（对应原项目 getKey Line 72-77）
  ///
  /// [url] 请求URL
  /// [key] Cookie的key
  ///
  /// 返回指定key的Cookie值，不存在时返回空字符串
  String getKey(String url, String key) {
    // 对应原项目 Line 73: val cookie = getCookie(url)
    final cookie = getCookie(url);
    // 对应原项目 Line 74: val sessionCookie = CookieManager.getSessionCookie(url)
    final domain = NetworkUtils.getSubDomain(url);
    final sessionCookie = cookieManager.getSessionCookie(domain);
    // 对应原项目 Line 75: val cookieMap = mergeCookiesToMap(cookie, sessionCookie)
    final cookieMap = cookieManager.mergeCookiesToMap([cookie, sessionCookie]);
    // 对应原项目 Line 76: return cookieMap[key] ?: ""
    return cookieMap[key] ?? '';
  }

  /// 移除Cookie（对应原项目 removeCookie）
  ///
  /// 同时删除内存和数据库记录
  void removeCookie(String key) {
    final domain = NetworkUtils.getSubDomain(key);
    _cookieMap.remove(domain);
    _lastUpdateMap.remove(domain);

    // 对应原项目 CacheManager.deleteMemory("${domain}_cookie") 和 deleteMemory("${domain}_session_cookie")
    cacheDeleteMemory('${domain}_cookie');
    cacheDeleteMemory('${domain}_session_cookie');

    // 从数据库删除（对应原项目 appDb.cookieDao.delete）
    _deleteCookieFromDb(domain);
  }

  /// 异步从数据库删除Cookie
  Future<void> _deleteCookieFromDb(String domain) async {
    try {
      await appDb.cookieDao.deleteByUrl(domain);
    } catch (e) {
      // 删除Cookie失败（原项目无日志）
    }
  }

  /// 清除所有Cookie（对应原项目 clear）
  ///
  /// 清空内存并删除数据库中的OkHttp Cookie
  void clear() {
    _cookieMap.clear();
    _lastUpdateMap.clear();

    // 清空数据库中的OkHttp Cookie（对应原项目 appDb.cookieDao.deleteOkHttp）
    _clearDb();
  }

  /// 异步清空数据库Cookie
  Future<void> _clearDb() async {
    try {
      await appDb.cookieDao.deleteOkHttp();
    } catch (e) {
      // 清空数据库Cookie失败（原项目无日志）
    }
  }

  /// 获取所有Cookie
  Map<String, String> getAllCookies() {
    return Map.unmodifiable(_cookieMap);
  }

  /// 检查Cookie是否存在
  bool hasCookie(String key) {
    final domain = NetworkUtils.getSubDomain(key);
    return _cookieMap.containsKey(domain);
  }

  /// 获取Cookie数量
  int get size => _cookieMap.length;

  /// 清理过期Cookie（简化版，实际应根据Cookie的Expires属性）
  void cleanExpiredCookies({int maxAge = 86400000}) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final expiredKeys = <String>[];

    _lastUpdateMap.forEach((key, timestamp) {
      if (now - timestamp > maxAge) {
        expiredKeys.add(key);
      }
    });

    for (final key in expiredKeys) {
      removeCookie(key);
    }
  }
}

/// 全局CookieStore实例
final cookieStore = CookieStore();
