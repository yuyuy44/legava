/// Cookie存储管理
///
/// 对应原项目: io.legado.app.help.http.CookieStore
///
/// 提供域级别的Cookie存储和检索
library;

/// Cookie存储器（单例）
class CookieStore {
  static final CookieStore _instance = CookieStore._internal();
  factory CookieStore() => _instance;
  CookieStore._internal();

  /// Cookie存储 `Map<domain, cookie>`
  final Map<String, String> _cookieMap = {};

  /// 最后更新时间 `Map<domain, timestamp>`
  final Map<String, int> _lastUpdateMap = {};

  /// 保存Cookie
  void setCookie(String key, String cookie) {
    if (key.isEmpty || cookie.isEmpty) return;

    _cookieMap[key] = cookie;
    _lastUpdateMap[key] = DateTime.now().millisecondsSinceEpoch;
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

  /// 获取Cookie
  String? getCookie(String key) {
    return _cookieMap[key];
  }

  /// 移除Cookie
  void removeCookie(String key) {
    _cookieMap.remove(key);
    _lastUpdateMap.remove(key);
  }

  /// 清除所有Cookie
  void clear() {
    _cookieMap.clear();
    _lastUpdateMap.clear();
  }

  /// 获取所有Cookie
  Map<String, String> getAllCookies() {
    return Map.unmodifiable(_cookieMap);
  }

  /// 检查Cookie是否存在
  bool hasCookie(String key) {
    return _cookieMap.containsKey(key);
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
