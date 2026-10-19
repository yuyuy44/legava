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

/// 注入 source / sourceApi / baseUrl / cookie / cache。
void injectSourceRuntimeGlobals(JavascriptRuntime engine, dynamic source) {
  Map<String, dynamic> json = <String, dynamic>{};
  try {
    final raw = source.toJson();
    if (raw is Map) {
      json = JsonUtils.snakeToCamelKeys(Map<String, dynamic>.from(raw));
    }
  } catch (_) {
    // 个别源对象没有 toJson，仍然提供空对象 + 方法
  }
  json.remove('mainJs');
  engine.evaluate('var source = ${jsonEncode(json)};');
  engine.evaluate('''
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
    var baseUrl = source.getKey();
    var cookie = {
      getCookie: function(tag) { return cookieGetCookie(tag); },
      setCookie: function(url, value) { return cookieSetCookie(url, value); }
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
/// `evalJS` 是同步 API，无法下载远程 jsLib；远程地址会被跳过，
/// 由调用方（如 JS 单文件源引擎）用异步路径加载。内联 JS / JSON 中的
/// 内联代码会直接求值。
void evaluateInlineJsLib(JavascriptRuntime engine, String? jsLib) {
  if (jsLib == null || jsLib.trim().isEmpty) return;
  final trimmed = jsLib.trimLeft();
  if (trimmed.startsWith('{')) {
    try {
      final decoded = jsonDecode(jsLib);
      if (decoded is Map) {
        for (final value in decoded.values) {
          if (value is! String || value.trim().isEmpty) continue;
          final uri = Uri.tryParse(value);
          if (uri != null && uri.hasScheme) continue;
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
