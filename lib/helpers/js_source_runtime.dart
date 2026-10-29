/// 书源 JS 运行环境绑定
///
/// 供 `BaseSource.evalJS` 等同步求值路径复用：注入上游约定的
/// `java`、`source`、`sourceApi`、`baseUrl`、`cookie`、`cache`。
library;

import 'dart:async';
import 'dart:convert';

import 'package:quickjs_engine/quickjs_engine.dart';

import '../utils/json_utils.dart';
import 'cache_manager.dart';
import 'http/cookie_store.dart';
import 'js_bridge.dart';
import 'js_extensions.dart';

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
void registerBookApiBindings(
  JsBridge bridge,
  dynamic Function()? bookGetter,
) {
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

  // kJavaObjectScript 中的规则上下文方法；evalJS 没有当前规则上下文，
  // 注册安全兜底，避免脚本调用时抛 not defined 中断整段执行。
  for (final name in <String>[
    'javaGetString',
    'javaReGetBook',
    'javaRefreshTocUrl',
    'javaRefreshExplore',
  ]) {
    bridge.register(name, (args) => '');
  }
  for (final name in <String>['javaGetStringList', 'javaGetElements']) {
    bridge.register(name, (args) => <dynamic>[]);
  }
  bridge.register('javaGetElement', (args) => null);
  bridge.register('javaSetContent', (args) => true);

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
    return '';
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
      return cacheGetFromMemory(args[0].toString())?.toString() ?? '';
    }
    return '';
  });
  bridge.register('cachePutMemory', (args) {
    if (args is List && args.length >= 2) {
      cachePutMemory(args[0].toString(), args[1]?.toString() ?? '');
      return true;
    }
    return false;
  });
}

/// 将 source 序列化为 camelCase 的 JS 对象字面量。
///
/// 排除 `mainJs` / `source` 这类运行时字段，避免循环引用或把运行时上下文
/// 写回源对象。
String sourceJsonLiteral(dynamic source) {
  Map<String, dynamic> json = <String, dynamic>{};
  try {
    final raw = source is Map ? source : source.toJson();
    if (raw is Map) {
      json = JsonUtils.snakeToCamelKeys(Map<String, dynamic>.from(raw));
    }
  } catch (_) {
    // 个别源对象没有 toJson，仍然提供空对象 + 方法
  }
  json.remove('mainJs');
  json.remove('source');
  // jsLib 常有 1MB+（番茄 1.4MB）。它已经在引擎初始化时单独求值，
  // 再塞进每次规则的 `var source = {...}` 会让脚本膨胀到 1.7MB，
  // QuickJS 在这种规模下会静默丢失 IIFE 的完成值
  //（现象：evalJSAsync 返回 null 但 isError 为 false）。
  // 规则里也从不读 source.jsLib，去掉不影响任何语义。
  json.remove('jsLib');
  try {
    return jsonEncode(json);
  } catch (_) {
    return '{}';
  }
}

/// 构建 `source` / `sourceApi` 绑定脚本。
///
/// QuickJS 不能直接暴露 Dart 对象，必须先序列化字段再补上方法；只注入
/// JSON 会让 `source.getVariable()` / `source.put()` 变成 undefined，
/// 订阅源 jsLib 里的 `bhost()` 等函数因此直接失败。
String buildSourceObjectScript(dynamic source) {
  return '''
    var source = ${sourceJsonLiteral(source)};
    source.getKey = function() { return sourceGetKey(); };
    source.getTag = function() { return sourceGetTag(); };
    source.getLoginInfo = function() { return sourceGetLoginInfo(); };
    source.putLoginInfo = function(v) { return sourcePutLoginInfo(v); };
    source.getLoginHeader = function() { return sourceGetLoginHeader(); };
    source.putLoginHeader = function(v) { return sourcePutLoginHeader(v); };
    source.getLoginInfoMap = function() {
      try { return JSON.parse(sourceGetLoginInfoMap()); } catch (e) { return null; }
    };
    source.getLoginHeaderMap = function() {
      try { return JSON.parse(sourceGetLoginHeaderMap()); } catch (e) { return null; }
    };
    source.getHeaderMap = function(hasLoginHeader) {
      try { return JSON.parse(sourceGetHeaderMap(hasLoginHeader === true)); } catch (e) { return {}; }
    };
    source.getVariable = function() { return sourceGetVariable(); };
    source.setVariable = function(v) { return sourceSetVariable(v); };
    source.put = function(k, v) { return sourcePut(k, v); };
    source.get = function(k) { return sourceGet(k); };
    source.getConcurrentRate = function() { return sourceGetConcurrentRate(); };
    source.putConcurrent = function(v) { return sourcePutConcurrent(v); };
    var sourceApi = source;
  ''';
}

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
    var cache = {
      get: function(key, onlyDisk) { return cacheGet(key, onlyDisk === true); },
      put: function(key, value, saveTime) { return cachePut(key, value, saveTime); },
      getFile: function(key) { return cacheGetFile(key); },
      putFile: function(key, value, saveTime) { return cachePutFile(key, value, saveTime); },
      delete: function(key) { return cacheDelete(key); },
      getFromMemory: function(key) { return cacheGetFromMemory(key); },
      putMemory: function(key, value) { return cachePutMemory(key, value); }
    };
  ''');
}

/// 同步求值内联 jsLib。
///
/// jsLib 支持 `{"name": "代码或 http URL"}` 形式（对应原项目
/// SharedJsScope.evaluateJsLib）：内联代码直接求值；远程地址在同步路径
/// 下无法下载，[resolveUrl] 用于读取**已缓存**的源码（如
/// SharedJsScope.getCachedJsSync），取不到就跳过——由异步入口
/// （evalJSAsync / prefetchRemoteJsLib）负责补下载。
void evaluateInlineJsLib(
  JavascriptRuntime engine,
  String? jsLib, {
  String? Function(String url)? resolveUrl,
}) {
  if (jsLib == null || jsLib.trim().isEmpty) return;
  final trimmed = jsLib.trimLeft();
  if (trimmed.startsWith('{')) {
    try {
      final decoded = jsonDecode(jsLib);
      if (decoded is Map) {
        for (final value in decoded.values) {
          if (value is! String || value.trim().isEmpty) continue;
          final uri = Uri.tryParse(value);
          if (uri != null && uri.hasScheme) {
            final cached = resolveUrl?.call(value);
            if (cached != null && cached.trim().isNotEmpty) {
              engine.evaluate(cached);
            }
            continue;
          }
          engine.evaluate(value);
        }
        return;
      }
    } catch (_) {
      // 不是合法 JSON，按普通 JS 处理
    }
  }
  engine.evaluate(jsLib);
}
