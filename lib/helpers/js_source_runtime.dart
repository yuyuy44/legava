/// 书源 JS 运行环境绑定
///
/// 供 `BaseSource.evalJS` 等同步求值路径复用：注入上游约定的
/// `java`、`source`、`sourceApi`、`baseUrl`、`cookie`、`cache`。
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter_qjs_next/flutter_qjs.dart';

import 'source_js_binding.dart' as source_binding;
import 'cache_js_binding.dart'; // cacheObjectScript（共享 cache 绑定）
import 'cache_manager.dart';
import 'http/cookie_store.dart';
import 'js_bridge.dart';
import 'js_extensions.dart';
import '../models/shared_js_scope.dart';
import 'rule_context_stubs.dart'; // registerRuleContextStubs
import 'cookie_js_binding.dart'; // registerCookieBindings / cookieObjectScript

/// 带 source 的 JsExtensions 包装。
class SourceJsExtensions with JsExtensions {
  SourceJsExtensions(dynamic src) {
    source = src;
  }
}

/// 注册 book 暴露给 JS 的方法（对应上游 `bindings["book"] = book`）。
///
/// 上游把 Book 实体直接塞进 JS 上下文，脚本里可以写
/// `book.getVariable("token")` / `book.putVariable(k, v)`；
/// 本端只能序列化字段，方法必须显式补上，否则脚本会报
/// `TypeError: not a function`（书源调试里很常见）。
void registerBookApiBindings(JsBridge bridge, dynamic Function()? bookGetter) {
  bridge.register('bookGetVariable', (args) {
    final book = bookGetter?.call();
    if (book == null || args is! List || args.isEmpty) return '';
    try {
      return book.getVariable(args[0].toString()) ?? '';
    } catch (_) {
      return '';
    }
  });
  bridge.register('bookPutVariable', (args) {
    final book = bookGetter?.call();
    if (book == null || args is! List || args.length < 2) return false;
    try {
      book.putVariable(args[0].toString(), args[1]?.toString());
      return true;
    } catch (_) {
      return false;
    }
  });
}

/// 构造 JS 里的 book 对象：字段 + 常用方法
///
/// [bookJson] 由调用方序列化（避免本文件依赖 JsonExtensions）。
String buildBookObjectScript(String bookJson) {
  final literal = bookJson.isEmpty ? 'null' : bookJson;
  return '''
    var book = $literal;
    if (book) {
      book.getVariable = function(k) { return bookGetVariable(k); };
      book.putVariable = function(k, v) { return bookPutVariable(k, v); };
      book.getUrl = function() { return book.bookUrl; };
      book.getName = function() { return book.name; };
      book.getAuthor = function() { return book.author; };
      book.getKind = function() { return book.type; };
    }
  ''';
}

/// 注册 source/sourceApi 暴露给 JS 的方法。
void registerSourceApiBindings(JsBridge bridge, dynamic source) {
  bridge.register('sourceGetKey', (args) {
    try {
      return source.getKey() ?? '';
    } catch (_) {
      return '';
    }
  });
  bridge.register('sourceGetTag', (args) {
    try {
      return source.getTag() ?? '';
    } catch (_) {
      return '';
    }
  });
  bridge.register('sourceGetLoginInfo', (args) {
    try {
      return source.getLoginInfo() ?? '';
    } catch (_) {
      return '';
    }
  });
  bridge.register('sourcePutLoginInfo', (args) {
    if (args is List && args.isNotEmpty) {
      try {
        return source.putLoginInfo(args[0]?.toString() ?? '');
      } catch (_) {
        return false;
      }
    }
    return false;
  });
  bridge.register('sourceGetLoginHeader', (args) {
    try {
      return source.getLoginHeader() ?? '';
    } catch (_) {
      return '';
    }
  });
  bridge.register('sourcePutLoginHeader', (args) {
    if (args is List && args.isNotEmpty) {
      try {
        source.putLoginHeader(args[0]?.toString() ?? '');
        return true;
      } catch (_) {
        return false;
      }
    }
    return false;
  });
  bridge.register('sourceGetLoginInfoMap', (args) {
    try {
      return jsonEncode(source.getLoginInfoMap() ?? const <String, String>{});
    } catch (_) {
      return '{}';
    }
  });
  bridge.register('sourceGetLoginHeaderMap', (args) {
    try {
      return jsonEncode(source.getLoginHeaderMap() ?? const <String, String>{});
    } catch (_) {
      return '{}';
    }
  });
  bridge.register('sourceGetHeaderMap', (args) {
    final hasLoginHeader = args is List && args.isNotEmpty && args[0] == true;
    try {
      return jsonEncode(source.getHeaderMap(hasLoginHeader: hasLoginHeader));
    } catch (_) {
      return '{}';
    }
  });
  bridge.register('sourceGetVariable', (args) {
    try {
      return source.getVariable() ?? '';
    } catch (_) {
      return '';
    }
  });
  bridge.register('sourceSetVariable', (args) {
    if (args is List && args.isNotEmpty) {
      try {
        source.setVariable(args[0]?.toString());
      } catch (_) {
        return false;
      }
    }
    return true;
  });
  bridge.register('sourcePut', (args) {
    if (args is List && args.length >= 2) {
      try {
        return source.put(args[0].toString(), args[1].toString()) ?? '';
      } catch (_) {
        return '';
      }
    }
    return '';
  });
  bridge.register('sourceGet', (args) {
    if (args is List && args.isNotEmpty) {
      try {
        return source.get(args[0].toString()) ?? '';
      } catch (_) {
        return '';
      }
    }
    return '';
  });
  bridge.register('sourceGetConcurrentRate', (args) {
    try {
      return source.concurrentRate ?? '';
    } catch (_) {
      return '';
    }
  });
  bridge.register('sourcePutConcurrent', (args) {
    if (args is List && args.isNotEmpty) {
      try {
        source.concurrentRate = args[0]?.toString();
      } catch (_) {
        return false;
      }
    }
    return true;
  });
  // 共享 source 脚本里补齐的登录/刷新方法
  bridge.register('sourceRemoveLoginHeader', (args) {
    try {
      source.removeLoginHeader();
      return true;
    } catch (_) {
      return false;
    }
  });
  bridge.register('sourceRemoveLoginInfo', (args) {
    try {
      source.removeLoginInfo();
      return true;
    } catch (_) {
      return false;
    }
  });
  bridge.register('sourceLogin', (args) {
    try {
      source.login();
      return true;
    } catch (_) {
      return false;
    }
  });
  bridge.register('sourceRefreshJSLib', (args) {
    // 对齐上游 refreshJSLib()：失效引用同一远程链接的所有来源缓存并重新下载
    try {
      final jsLib = source is Map
          ? source['jsLib']?.toString()
          : (source as dynamic).jsLib?.toString();
      unawaited(SharedJsScope.refreshJSLib(jsLib));
      return true;
    } catch (_) {
      return false;
    }
  });
}

/// 注册 java / cookie / cache 依赖的底层桥接方法。
void registerJavaRuntimeBindings(JsBridge bridge, dynamic source) {
  bridge.register('javaPut', (args) {
    if (args is List && args.length >= 2) {
      try {
        return source.put(args[0].toString(), args[1].toString()) ?? '';
      } catch (_) {
        return '';
      }
    }
    return '';
  });
  bridge.register('javaGet', (args) {
    if (args is List && args.isNotEmpty) {
      try {
        return source.get(args[0].toString()) ?? '';
      } catch (_) {
        return '';
      }
    }
    return '';
  });

  // 规则上下文方法的兜底（带诊断日志 + 真实刷新事件）。
  // javaRefreshExplore 由 JsBridge 全局注册，不在此列，不能被空值覆盖。
  registerRuleContextStubs(
    bridge,
    scopeLabel: 'evalJS',
    sourceUrl: source?.getKey?.call()?.toString() ?? '',
  );

  // java.cacheContent（对应上游 JsExtensions.cacheContent）
  //
  // 只在批量正文上下文里有效：书源在 contentBatch 规则（或 JS 源的
  // getContentBatch 函数）里每处理完一章调用它回存正文。
  // 没有上下文时按上游语义报错（上游抛 NoStackTraceException）。
  bridge.register('javaCacheContent', (args) async {
    final context = bridge.batchContext;
    if (context == null) {
      throw Exception('java.cacheContent 只能在批量正文规则中调用');
    }
    if (args is! List || args.isEmpty) return false;
    final identifier = args[0];
    final content = args.length > 1 ? args[1]?.toString() ?? '' : '';
    return await context.saveContent(identifier, content);
  });

  // cookie 对象（对应上游 bindings["cookie"] = CookieStore）
  bridge.register('cookieGetCookie', (args) {
    if (args is List && args.isNotEmpty) {
      return cookieStore.getCookie(args[0].toString()) ?? '';
    }
    return '';
  });
  bridge.register('cookieSetCookie', (args) {
    if (args is List && args.length >= 2) {
      cookieStore.setCookie(args[0].toString(), args[1].toString());
    }
    return true;
  });
  // cookie.getKey(url, name)：取单个 Cookie 的值（对应上游 CookieStore.getKey）
  bridge.register('cookieGetKey', (args) {
    if (args is List && args.length >= 2) {
      return cookieStore.getKey(args[0].toString(), args[1].toString());
    }
    return '';
  });
  bridge.register('cookieReplaceCookie', (args) {
    if (args is List && args.length >= 2) {
      cookieStore.replaceCookie(args[0].toString(), args[1].toString());
      return true;
    }
    return false;
  });
  bridge.register('cookieRemoveCookie', (args) {
    if (args is List && args.isNotEmpty) {
      cookieStore.removeCookie(args[0].toString());
    }
    return null;
  });

  // cookie 全方法统一由共享绑定注册（后注册覆盖上面的历史同名桥）
  registerCookieBindings(bridge);

  // cache 对象（对应上游 bindings["cache"] = CacheManager）
  bridge.register('cacheGet', (args) {
    if (args is List && args.isNotEmpty) {
      final key = args[0].toString();
      final onlyDisk = args.length >= 2 && args[1] == true;
      if (!onlyDisk) {
        final memoryValue = cacheGetFromMemory(key);
        if (memoryValue != null) return memoryValue.toString();
      }
      unawaited(
        cacheGet(key, onlyDisk: onlyDisk)
            .then((value) {
              if (value != null) cachePutMemory(key, value);
            })
            .catchError((_) {}),
      );
    }
    return null;
  });
  bridge.register('cachePut', (args) {
    if (args is List && args.length >= 2) {
      final saveTime = args.length >= 3 && args[2] is num
          ? (args[2] as num).toInt()
          : 0;
      cachePutSync(args[0].toString(), args[1].toString(), saveTime: saveTime);
      return true;
    }
    return false;
  });
  bridge.register('cacheGetFile', (args) {
    if (args is List && args.isNotEmpty) {
      return cacheGetFromMemory(args[0].toString())?.toString();
    }
    return null;
  });
  bridge.register('cachePutFile', (args) {
    if (args is List && args.length >= 2) {
      final saveTime = args.length >= 3 && args[2] is num
          ? (args[2] as num).toInt()
          : 0;
      cachePutSync(args[0].toString(), args[1].toString(), saveTime: saveTime);
      return true;
    }
    return false;
  });
  bridge.register('cacheDelete', (args) {
    if (args is List && args.isNotEmpty) {
      final key = args[0].toString();
      cacheDeleteMemory(key);
      unawaited(cacheDelete(key).catchError((_) {}));
      return true;
    }
    return false;
  });
  bridge.register('cacheGetFromMemory', (args) {
    if (args is List && args.isNotEmpty) {
      return cacheGetFromMemory(args[0].toString())?.toString();
    }
    return null;
  });
  bridge.register('cachePutMemory', (args) {
    if (args is List && args.length >= 2) {
      cachePutMemory(args[0].toString(), args[1]?.toString() ?? '');
      return true;
    }
    return false;
  });
  bridge.register('cacheDeleteMemory', (args) {
    if (args is List && args.isNotEmpty) {
      cacheDeleteMemory(args[0].toString());
      return true;
    }
    return false;
  });
}

/// 书源字段序列化（转发到共享实现，保持旧调用点兼容）
///
/// 三套 JS 作用域曾各自生成 `source`，字段/方法不一致；现在统一由
/// `source_js_binding.dart` 生成。
String sourceJsonLiteral(dynamic source) =>
    source_binding.sourceFieldsLiteral(source);

/// 构建统一的 `source` / `sourceApi` 绑定脚本（转发到共享实现）
String buildSourceObjectScript(dynamic source) =>
    source_binding.buildSourceObjectScript(source);

/// 注入 source / sourceApi / baseUrl / cookie / cache。
void injectSourceRuntimeGlobals(JavascriptRuntime engine, dynamic source) {
  engine.evaluate(buildSourceObjectScript(source));
  engine.evaluate('''
    var baseUrl = source.getKey();
    var cookie = {
      getCookie: function(tag) { return cookieGetCookie(tag); },
      getKey: function(url, key) { return cookieGetKey(url, key); },
      setCookie: function(url, value) { return cookieSetCookie(url, value); },
      replaceCookie: function(url, value) { return cookieReplaceCookie(url, value); },
      removeCookie: function(url) { return cookieRemoveCookie(url); }
    };
  ''');
  // cache 与规则 / JS 单文件源 / 发现页共用同一份绑定
  // 补齐 cookie 的 clear / cookieToMap / mapToCookie / setWebCookie 等
  engine.evaluate(cookieObjectScript);
  engine.evaluate(cacheObjectScript);
}

/// 同步求值内联 jsLib。
///
/// jsLib 支持 `{"name": "代码或 http URL"}` 形式（对应原项目
/// SharedJsScope.evaluateJsLib）：内联代码直接求值；远程地址在同步路径
/// 下无法下载，[resolveUrl] 用于读取**已缓存**的源码（如
/// SharedJsScope.getCachedJsSync），取不到就跳过——由异步入口
/// （evalJSAsync / prefetchRemoteJsLib）负责补下载。
/// 把 jsLib 规范化为可直接求值的 JS 源码。
///
/// `{"name": "代码或 URL"}` 形式需要展开；远程 URL 只在同步路径读取已缓存
/// 源码，取不到则跳过，保留原行为。
String normalizeInlineJsLib(
  String? jsLib, {
  String? Function(String url)? resolveUrl,
}) {
  if (jsLib == null || jsLib.trim().isEmpty) return '';
  final trimmed = jsLib.trimLeft();
  if (trimmed.startsWith('{')) {
    try {
      final decoded = jsonDecode(jsLib);
      if (decoded is Map) {
        final parts = <String>[];
        for (final value in decoded.values) {
          if (value is! String || value.trim().isEmpty) continue;
          final uri = Uri.tryParse(value);
          if (uri != null && uri.hasScheme) {
            final cached = resolveUrl?.call(value);
            if (cached != null && cached.trim().isNotEmpty) {
              parts.add(cached);
            }
            continue;
          }
          parts.add(value);
        }
        return parts.join('\n');
      }
    } catch (_) {
      // 不是合法 JSON，按普通 JS 处理
    }
  }
  return jsLib;
}

void evaluateInlineJsLib(
  JavascriptRuntime engine,
  String? jsLib, {
  String? Function(String url)? resolveUrl,
}) {
  final normalized = normalizeInlineJsLib(jsLib, resolveUrl: resolveUrl);
  if (normalized.isEmpty) return;
  engine.evaluate(normalized);
}
