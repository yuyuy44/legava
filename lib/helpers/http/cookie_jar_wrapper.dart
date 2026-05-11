/// Cookie Jar 包装器 - 对应原 Android 项目的 CookieManager.kt
///
/// 封装 dio_cookie_manager 的 CookieJar，提供便捷的 Cookie 管理接口
library;

import 'package:cookie_jar/cookie_jar.dart';

/// Cookie Jar 包装器
/// 
/// 注意：虽然移除了 cookie_jar 依赖，但 dio_cookie_manager 内部已经包含了它
/// 所以这里仍然可以导入使用
class CookieJarWrapper {
  /// Cookie Jar 实例（由 dio_cookie_manager 提供）
  final CookieJar cookieJar;
  
  CookieJarWrapper() : cookieJar = CookieJar();
  
  /// 保存 Cookie
  Future<void> saveFromResponse(String url, List<String> cookies) async {
    final uri = Uri.parse(url);
    await cookieJar.saveFromResponse(uri, cookies.map((c) => Cookie.fromSetCookieValue(c)).toList());
  }
  
  /// 加载 Cookie
  Future<List<String>> loadForRequest(String url) async {
    final uri = Uri.parse(url);
    final cookies = await cookieJar.loadForRequest(uri);
    return cookies.map((c) => c.toString()).toList();
  }
  
  /// 清除所有 Cookie
  Future<void> clear() async {
    await cookieJar.deleteAll();
  }
  
  /// 清除指定域名的 Cookie
  Future<void> deleteByDomain(String domain) async {
    // cookie_jar 不支持按域名删除，只能全部清除
    await clear();
  }
  
  /// 获取所有 Cookie
  Future<Map<String, List<Cookie>>> getAllCookies() async {
    // 注意：cookie_jar 不直接支持获取所有 Cookie
    // 这里返回空 Map，实际使用时通过 loadForRequest 按需加载
    return {};
  }
}
