/// Cookie存储管理
///
/// 对应原项目: io.legado.app.help.http.CookieStore
///
/// 提供域级别的Cookie存储和检索，同时持久化到数据库
library;

import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/cookie.dart' as cookie_entity;
import 'package:legado_flutter/utils/network_utils.dart';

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
      print('CookieStore.initFromDb - 加载Cookie失败: $e');
    }
  }

  /// 保存Cookie（对应原项目 setCookie）
  ///
  /// 同时保存到内存和数据库
  void setCookie(String key, String cookie) {
    if (key.isEmpty || cookie.isEmpty) return;

    final domain = NetworkUtils.getSubDomain(key);

    _cookieMap[domain] = cookie;
    _lastUpdateMap[domain] = DateTime.now().millisecondsSinceEpoch;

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
      print('CookieStore._persistCookie - 保存Cookie到数据库失败: $e');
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

    final oldCookie = getCookie(key);
    if (oldCookie == null || oldCookie.isEmpty) {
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
      if (value.isNotEmpty || value == 'null') {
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

  /// 获取Cookie（对应原项目 getCookie）
  ///
  /// 先从内存读取，若内存无则从数据库读取
  String? getCookie(String key) {
    final domain = NetworkUtils.getSubDomain(key);
    return _cookieMap[domain];
  }

  /// 移除Cookie（对应原项目 removeCookie）
  ///
  /// 同时删除内存和数据库记录
  void removeCookie(String key) {
    final domain = NetworkUtils.getSubDomain(key);
    _cookieMap.remove(domain);
    _lastUpdateMap.remove(domain);

    // 从数据库删除（对应原项目 appDb.cookieDao.delete）
    _deleteCookieFromDb(domain);
  }

  /// 异步从数据库删除Cookie
  Future<void> _deleteCookieFromDb(String domain) async {
    try {
      await appDb.cookieDao.deleteByUrl(domain);
    } catch (e) {
      print('CookieStore._deleteCookieFromDb - 删除Cookie失败: $e');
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
      print('CookieStore._clearDb - 清空数据库Cookie失败: $e');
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
