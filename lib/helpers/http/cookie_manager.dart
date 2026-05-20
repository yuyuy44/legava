/// Cookie管理器
/// 
/// 对应原项目: io.legado.app.help.http.CookieManager
/// 
/// 提供Cookie的解析、合并和管理功能
library;

import 'cookie_store.dart';
import '../../utils/network_utils.dart';

/// Cookie管理器
class CookieManager {
  static final CookieManager _instance = CookieManager._internal();
  factory CookieManager() => _instance;
  CookieManager._internal();

  /// CookieStore引用
  final CookieStore _store = CookieStore();

  /// 从Set-Cookie响应头解析并保存Cookie
  /// 
  /// [url] 请求URL
  /// [setCookieHeader] Set-Cookie响应头值
  void saveCookieFromResponse(String url, String setCookieHeader) {
    if (setCookieHeader.isEmpty) return;
    
    try {
      final domain = NetworkUtils.getSubDomain(url);

      // 解析Cookie名值对（简化版，不处理Expires/Path等属性）
      final cookies = <String>[];
      final parts = setCookieHeader.split(';');
      
      for (final part in parts) {
        final trimmed = part.trim();
        if (trimmed.contains('=')) {
          final kv = trimmed.split('=');
          if (kv.length >= 2 && !kv[0].toLowerCase().startsWith('path') &&
              !kv[0].toLowerCase().startsWith('domain') &&
              !kv[0].toLowerCase().startsWith('expires') &&
              !kv[0].toLowerCase().startsWith('max-age') &&
              !kv[0].toLowerCase().startsWith('secure') &&
              !kv[0].toLowerCase().startsWith('httponly')) {
            cookies.add('${kv[0]}=${kv.sublist(1).join('=')}');
          }
        }
      }
      
      if (cookies.isNotEmpty) {
        final cookieStr = cookies.join('; ');
        _store.setCookie(domain, cookieStr);
      }
    } catch (e) {
      // 解析失败，忽略
    }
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

  /// 合并多个Cookie
  /// 
  /// [cookies] Cookie列表
  String mergeCookies(List<String> cookies) {
    return cookies.where((c) => c.isNotEmpty).join('; ');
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
}

/// 全局CookieManager实例
final cookieManager = CookieManager();
