/// JS 侧 `cookie` 对象的统一绑定
///
/// 上游 `bindings["cookie"] = CookieStore`，书源脚本用它在登录/过验证流程里
/// 读写 Cookie。本端原先在四个作用域各写了一份 `var cookie = {...}`，都只有
/// 5 个方法，且 AnalyzeUrl 用的桥名还和别处不同；`clear / cookieToMap /
/// mapToCookie / setWebCookie / hasCookie` 等上游 API 全部缺失。
library;

import 'http/cookie_store.dart';
import 'js_bridge.dart';

/// 注册 cookie 相关桥
///
/// `cookieGet` / `cookieSet` 是 AnalyzeUrl 早期使用的别名，一并注册，
/// 避免旧脚本里的桥名突然失效。
void registerCookieBindings(JsBridge bridge) {
  bridge.register('cookieGetCookie', (args) {
    if (args is List && args.isNotEmpty) {
      return cookieStore.getCookie(args[0].toString()) ?? '';
    }
    return '';
  });
  // 上游 CookieStore 的写入/删除方法返回 Unit（JS 里是 undefined/空串）。
  // 这里必须返回 null：书源常把它们写进 `{{cookie.setCookie(...)}}`，
  // 若返回 true 会拼出 "true/search?q=..." 这种坏 URL。
  bridge.register('cookieSetCookie', (args) {
    if (args is List && args.length >= 2) {
      cookieStore.setCookie(args[0].toString(), args[1].toString());
    }
    return null;
  });
  bridge.register('cookieReplaceCookie', (args) {
    if (args is List && args.length >= 2) {
      cookieStore.replaceCookie(args[0].toString(), args[1].toString());
    }
    return null;
  });
  bridge.register('cookieRemoveCookie', (args) {
    if (args is List && args.isNotEmpty) {
      cookieStore.removeCookie(args[0].toString());
    }
    return null;
  });
  bridge.register('cookieGetKey', (args) {
    if (args is List && args.length >= 2) {
      return cookieStore.getKey(args[0].toString(), args[1].toString());
    }
    return '';
  });
  bridge.register('cookieClear', (args) {
    cookieStore.clear();
    return null;
  });
  bridge.register('cookieHasCookie', (args) {
    if (args is List && args.isNotEmpty) {
      return cookieStore.hasCookie(args[0].toString());
    }
    return false;
  });
  bridge.register('cookieGetAllCookies', (args) {
    return cookieStore.getAllCookies();
  });
  bridge.register('cookieGetNoSession', (args) {
    if (args is List && args.isNotEmpty) {
      return cookieStore.getCookieNoSessionFromMemory(args[0].toString());
    }
    return '';
  });
  // Cookie 串 <-> Map，上游 CookieStore 的 @JavascriptInterface 方法
  bridge.register('cookieToMap', (args) {
    if (args is List && args.isNotEmpty) {
      return cookieStore.cookieToMap(args[0].toString());
    }
    return <String, String>{};
  });
  bridge.register('mapToCookie', (args) {
    if (args is List && args.isNotEmpty && args[0] is Map) {
      final map = (args[0] as Map).map(
        (k, v) => MapEntry(k.toString(), v?.toString() ?? ''),
      );
      return cookieStore.mapToCookie(map) ?? '';
    }
    return '';
  });
  // WebView 拿到的 Cookie 写回书源存储（上游 setWebCookie）
  bridge.register('cookieSetWebCookie', (args) {
    if (args is List && args.length >= 2) {
      cookieStore.setCookie(args[0].toString(), args[1].toString());
    }
    return null;
  });

  // AnalyzeUrl 早期桥名别名
  bridge.register('cookieGet', (args) {
    if (args is List && args.isNotEmpty) {
      return cookieStore.getCookie(args[0].toString()) ?? '';
    }
    return '';
  });
  bridge.register('cookieSet', (args) {
    if (args is List && args.length >= 2) {
      cookieStore.setCookie(args[0].toString(), args[1].toString());
    }
    return null;
  });
}

/// 把完整方法集追加到作用域里的 `cookie` 对象
///
/// 各作用域历史上各自写过一份只有 5 个方法的 `var cookie = {...}`。
/// 这里用 Object.assign 补齐（同名方法也统一到共享实现），不改原有声明；
/// 没有声明过 cookie 的作用域（发现页）则先建一个空对象。
/// 配合 [registerCookieBindings] 后注册，可覆盖各处的历史同名桥。
const String cookieObjectScript = '''
if (typeof cookie === 'undefined') { var cookie = {}; }
Object.assign(cookie, {
  getCookie: function(tag) { return cookieGetCookie(tag); },
  getKey: function(url, key) { return cookieGetKey(url, key); },
  setCookie: function(url, value) { return cookieSetCookie(url, value); },
  replaceCookie: function(url, value) { return cookieReplaceCookie(url, value); },
  removeCookie: function(url) { return cookieRemoveCookie(url); },
  clear: function() { return cookieClear(); },
  // 桥把 bool 序列化成字符串；不转回来的话 'false' 也是 truthy，
  // `if (cookie.hasCookie(url))` 会恒为真。
  hasCookie: function(url) {
    var v = cookieHasCookie(url);
    return v === true || String(v) === 'true';
  },
  getAllCookies: function() { return cookieGetAllCookies(); },
  getCookieNoSessionFromMemory: function(domain) {
    return cookieGetNoSession(domain);
  },
  cookieToMap: function(value) { return cookieToMap(value); },
  mapToCookie: function(value) { return mapToCookie(value); },
  setWebCookie: function(url, value) {
    return cookieSetWebCookie(url, value);
  }
});
''';
