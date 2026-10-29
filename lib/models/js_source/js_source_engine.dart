/// JS 单文件书源执行引擎 - 对应原项目 model/jsSource/JsSourceEngine.kt
///
/// 每个调用创建独立 QuickJS 引擎（对应上游 Rhino Context.enter().use {}），
/// 执行书源 mainJs 后通过顶层函数与 `sourceApi` 完成读取：
/// - search / explore → 书籍列表 JSON
/// - getBookInfo → 书籍对象 JSON
/// - getChapters → 章节列表 JSON
/// - getContent / getContentBatch → 正文
/// - getReviewSummary / getReviewDetail / getReviewReplies → 段评
///
/// 运行环境对齐上游 `JsSourceEngine.buildScope()`：脚本可直接使用
/// `java`、`source`、`sourceApi`、`baseUrl`、`cookie`、`cache`，并共享
/// 书源 `jsLib` 中定义的函数/变量。
library;

import 'dart:async';
import 'dart:convert';

import 'package:quickjs_engine/quickjs_engine.dart';

import '../../helpers/http/unified_http.dart';
import '../../constants/app_log.dart';
import '../../data/app_database.dart';
import '../../data/entities/book.dart';
import '../../data/entities/book_chapter.dart';
import '../../data/entities/book_source.dart';
import '../../exceptions/no_stack_trace_exception.dart';
import '../../helpers/cache_manager.dart';
import '../../helpers/http/cookie_store.dart';
import '../../helpers/book/book_help.dart'; // BookHelp.saveContent
import '../../helpers/js_bridge.dart';
import '../../models/batch_content_context.dart'; // BatchContentContext
import '../../models/shared_js_scope.dart'; // SharedJsScope（CryptoJS 装载）
import '../../helpers/js_extensions.dart';
import '../../helpers/js_packages.dart';
import '../../models/analyze_rule/java_bindings.dart';
import '../../utils/js_engine/js_engine_manager.dart';
import '../../utils/json_utils.dart'; // JsonUtils.snakeToCamelKeys

/// JS 书源函数调用结果
class JsCallResult {
  /// 函数是否存在
  final bool exists;

  /// 函数返回值（JSON 字符串或原始字符串）
  final String? value;

  const JsCallResult({required this.exists, this.value});

  static const missing = JsCallResult(exists: false);
}

/// 带 source 的 JsExtensions 包装。
///
/// `JsExtensions.ajaxAsync` 等网络方法从 `source` 字段读取书源请求头 /
/// Cookie 配置，直接使用 BookSource 时该字段为空，这里显式注入。
class _JsSourceExtensions with JsExtensions {
  _JsSourceExtensions(dynamic src) {
    source = src;
  }
}

/// JS 单文件书源执行引擎
class JsSourceEngine {
  final BookSource source;

  /// 书籍（详情/目录/正文/段评调用时注入）
  final Book? book;

  /// 章节（正文/段评调用时注入）
  final BookChapter? chapter;

  /// 已下载 jsLib 源码缓存（按 URL）
  static final Map<String, String> _jsLibCache = {};

  JsSourceEngine(this.source, {this.book, this.chapter});

  /// 调用顶层函数并取返回值（对应原项目 callFunction）
  ///
  /// [args] 参数名与 JS 值的映射（对应上游 listOf("name" to value)）。
  /// 函数不存在时返回 [JsCallResult.missing]。
  ///
  /// [batchContext] 批量正文上下文：非空时 `java.cacheContent` 可用
  /// （上游由 JsSourceBook.getContentBatchAwait 提供）。
  Future<JsCallResult> callFunction(
    String name, [
    Map<String, Object?> args = const {},
    BatchContentContext? batchContext,
  ]) async {
    final mainJs = source.mainJs;
    if (mainJs == null || mainJs.isEmpty) {
      throw const NoStackTraceException('JS书源源码为空');
    }

    // 注意：这里不能使用 JsEngineManager.withEngine()。它会在 block 返回后
    // 立即 dispose 引擎，而 JS 函数里的 java.ajax 是异步的，dispose 后
    // Promise 永远无法 resolve。这里手动持有引擎，等异步结果返回后再释放。
    final engine = JsEngineManager.createRuntime();
    try {
      final bridge = JsBridge(engine, jsExt: _JsSourceExtensions(source));
      bridge.registerAllSync();
      JsPackages.registerTo(bridge);
      _registerSourceBindings(bridge);
      _registerRuntimeBindings(bridge);
      // 批量正文上下文：仅 getContentBatch 传入时 java.cacheContent 才可用
      bridge.batchContext = batchContext;

      // Packages.java.* 兼容层与 java 对象要先于 jsLib / mainJs 注入。
      engine.evaluate(JsPackages.jsSource);
      engine.evaluate(kJavaObjectScript);
      _injectRuntimeGlobals(engine);

      // 对齐上游：JS 书源作用域里也装 CryptoJS（SharedJsScope.getCryptoScope）
      await SharedJsScope.installCryptoJs(engine);

      // jsLib 必须在同一个引擎里求值：不同引擎不共享全局变量。
      await _evaluateJsLib(engine);

      // jsLib 可能声明了同名全局变量，重新注入运行时对象，保证以书源实体为准。
      engine.evaluate(kJavaObjectScript);
      _injectRuntimeGlobals(engine);
      _injectContextObjects(engine);

      final mainResult = engine.evaluate(mainJs);
      if (mainResult.isError) {
        throw NoStackTraceException('JS书源执行失败: ${mainResult.stringResult}');
      }

      if (!_hasFunction(engine, name)) return JsCallResult.missing;
      return await _invokeFunction(engine, bridge, name, args);
    } finally {
      try {
        engine.dispose();
      } catch (_) {
        // 释放失败不影响调用结果
      }
    }
  }

  /// 调用可选函数（不存在不抛错，对应原项目 callOptionalFunction）
  Future<JsCallResult?> callOptionalFunction(
    String name, [
    Map<String, Object?> args = const {},
  ]) async {
    final result = await callFunction(name, args);
    return result.exists ? result : null;
  }

  /// 注册 source/sourceApi 暴露给 JS 的方法。
  void _registerSourceBindings(JsBridge bridge) {
    bridge.register('sourceGetKey', (args) => source.getKey());
    bridge.register('sourceGetTag', (args) => source.getTag());
    bridge.register('sourceGetLoginInfo', (args) {
      try {
        return source.getLoginInfo() ?? '';
      } catch (_) {
        return '';
      }
    });
    bridge.register('sourcePutLoginInfo', (args) {
      if (args is List && args.isNotEmpty) {
        return source.putLoginInfo(args[0]?.toString() ?? '');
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
        source.putLoginHeader(args[0]?.toString() ?? '');
        return true;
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
        return jsonEncode(
          source.getLoginHeaderMap() ?? const <String, String>{},
        );
      } catch (_) {
        return '{}';
      }
    });
    bridge.register('sourceGetHeaderMap', (args) {
      final hasLoginHeader =
          args is List && args.isNotEmpty && args[0] == true;
      try {
        return jsonEncode(
          source.getHeaderMap(hasLoginHeader: hasLoginHeader),
        );
      } catch (_) {
        return '{}';
      }
    });
    bridge.register('sourceGetVariable', (args) {
      try {
        return source.getVariable();
      } catch (_) {
        return '';
      }
    });
    bridge.register('sourceSetVariable', (args) {
      if (args is List && args.isNotEmpty) {
        source.setVariable(args[0]?.toString());
      }
      return true;
    });
    bridge.register('sourcePut', (args) {
      if (args is List && args.length >= 2) {
        return source.put(args[0].toString(), args[1].toString());
      }
      return '';
    });
    bridge.register('sourceGet', (args) {
      if (args is List && args.isNotEmpty) {
        return source.get(args[0].toString());
      }
      return '';
    });
    bridge.register(
      'sourceGetConcurrentRate',
      (args) => source.concurrentRate ?? '',
    );
    bridge.register('sourcePutConcurrent', (args) {
      if (args is List && args.isNotEmpty) {
        source.concurrentRate = args[0]?.toString();
      }
      return true;
    });
  }

  /// 注册 java / cookie / cache 依赖的底层桥接方法。
  void _registerRuntimeBindings(JsBridge bridge) {
    // java.put / java.get：保存跨次执行的状态（如当前频道）。
    bridge.register('javaPut', (args) {
      if (args is List && args.length >= 2) {
        try {
          return source.put(args[0].toString(), args[1].toString());
        } catch (_) {
          return '';
        }
      }
      return '';
    });
    bridge.register('javaGet', (args) {
      if (args is List && args.isNotEmpty) {
        try {
          return source.get(args[0].toString());
        } catch (_) {
          return '';
        }
      }
      return '';
    });

    // kJavaObjectScript 中的规则上下文方法。JS 单文件源没有当前规则
    // 上下文，注册安全兜底，避免脚本调用时抛 not defined 中断整段执行。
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
    bridge.register('cookieSetCookie', (args) {
      if (args is List && args.length >= 2) {
        cookieStore.setCookie(args[0].toString(), args[1].toString());
      }
      return true;
    });

    // cache 对象（对应上游 bindings["cache"] = CacheManager）
    //
    // 平台限制：Drift 数据库只能异步访问。同步 get 先读内存，未命中时
    // 触发一次异步读，下一次调用即可命中；put 同步写内存并异步落盘。
    bridge.register('cacheGet', (args) {
      if (args is List && args.isNotEmpty) {
        final key = args[0].toString();
        final onlyDisk = args.length >= 2 && args[1] == true;
        if (!onlyDisk) {
          final memoryValue = cacheGetFromMemory(key);
          if (memoryValue != null) return memoryValue.toString();
        }
        // onlyDisk 时跳过内存，直接从数据库读取；同步桥接无法等待，
        // 读回后写入内存，下一次调用可命中。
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
        final key = args[0].toString();
        final value = args[1].toString();
        final saveTime = args.length >= 3 && args[2] is num
            ? (args[2] as num).toInt()
            : 0;
        cachePutSync(key, value, saveTime: saveTime);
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
        final key = args[0].toString();
        final value = args[1].toString();
        final saveTime = args.length >= 3 && args[2] is num
            ? (args[2] as num).toInt()
            : 0;
        cachePutSync(key, value, saveTime: saveTime);
        return true;
      }
      return false;
    });
    bridge.register('cacheDelete', (args) {
      if (args is List && args.isNotEmpty) {
        final key = args[0].toString();
        cacheDeleteMemory(key);
        unawaited(cacheDelete(key));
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
  ///
  /// 在 jsLib 前后各调用一次：jsLib 可能声明同名变量，后一次保证以书源
  /// 实体为准（旧版脚本仍可用 mainJs 内的 `var source = {...}` 覆盖 source，
  /// 但 `sourceApi` 始终指向运行时书源）。
  void _injectRuntimeGlobals(JavascriptRuntime engine) {
    final json = JsonUtils.snakeToCamelKeys(source.toJson());
    // mainJs 是源码，不需要暴露给脚本，避免把整段脚本塞进环境。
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

  /// 注入 book / chapter 上下文。
  void _injectContextObjects(JavascriptRuntime engine) {
    if (book != null) {
      final json = JsonUtils.snakeToCamelKeys(book!.toJson());
      engine.evaluate('var book = ${jsonEncode(json)};');
    }
    if (chapter != null) {
      final json = JsonUtils.snakeToCamelKeys(chapter!.toJson());
      engine.evaluate('var chapter = ${jsonEncode(json)};');
    }
  }

  /// 把 jsLib 求值进当前引擎。
  ///
  /// jsLib 支持两种形式（与 SharedJsScope 一致）：
  /// - 直接是 JS 源码；
  /// - JSON 对象，值为 JS 源码或远程 JS 地址。
  Future<void> _evaluateJsLib(JavascriptRuntime engine) async {
    final lib = source.jsLib;
    if (lib == null || lib.trim().isEmpty) return;

    final trimmed = lib.trimLeft();
    if (trimmed.startsWith('{')) {
      try {
        final decoded = jsonDecode(lib);
        if (decoded is Map) {
          for (final value in decoded.values) {
            if (value is! String || value.trim().isEmpty) continue;
            final js = await _loadJsLibSource(value);
            if (js != null) _tryEvaluate(engine, js);
          }
          return;
        }
      } catch (_) {
        // 不是合法 JSON，按普通 JS 源码处理
      }
    }
    _tryEvaluate(engine, lib);
  }

  Future<String?> _loadJsLibSource(String value) async {
    final uri = Uri.tryParse(value);
    if (uri == null || !uri.hasScheme) {
      // JSON 配置里也可能是内联 JS 文本
      return value;
    }
    final cached = _jsLibCache[value];
    if (cached != null) return cached;
    try {
      final response = await UnifiedHttp().get(value);
      final js = response.body;
      if (js != null && js.isNotEmpty) {
        _jsLibCache[value] = js;
        return js;
      }
    } catch (e) {
      AppLog().put('下载 JS 书源 jsLib 失败: $value', error: e);
    }
    return null;
  }

  void _tryEvaluate(JavascriptRuntime engine, String script) {
    try {
      engine.evaluate(script);
    } catch (e) {
      // jsLib 求值失败不应阻断 mainJs；真实错误会在调用函数时暴露
      AppLog().put('JS 书源 jsLib 求值失败', error: e);
    }
  }

  /// 构造参数声明并异步调用顶层函数。
  ///
  /// JS 函数可能内部 await java.ajax，因此必须包在 async IIFE 里等待，
  /// 再通过 sendMessage 把 JSON 字符串回传给 Dart。同步 evaluate 只能
  /// 拿到 Promise 对象，JSON.stringify 后会变成 `{}`。
  Future<JsCallResult> _invokeFunction(
    JavascriptRuntime engine,
    JsBridge bridge,
    String name,
    Map<String, Object?> args,
  ) async {
    final completer = Completer<String?>();
    final handler =
        '_jsSourceResult_${DateTime.now().microsecondsSinceEpoch}';

    bridge.register(handler, (dynamic value) {
      if (completer.isCompleted) return null;
      if (value == null) {
        completer.complete(null);
      } else if (value is String) {
        completer.complete(value);
      } else {
        completer.complete(jsonEncode(value));
      }
      return null;
    });

    final buffer = StringBuffer();
    _writeArgs(buffer, args);
    final callArgs = args.keys.join(', ');
    // 不要在这里无条件使用 await：QuickJS 的同步 evaluate 不会自动冲刷
    // 微任务，纯同步函数如果被包成 async/await，结果会永远等不到。
    // 因此先直接调用；只有返回值确实是 thenable 时才挂 then。
    buffer.writeln('(function() {');
    buffer.writeln('  function __send(v) {');
    buffer.writeln(
      '    var __json = (v === undefined) ? "null" : JSON.stringify(v);',
    );
    buffer.writeln(
      '    sendMessage(${jsonEncode(handler)}, JSON.stringify(__json));',
    );
    buffer.writeln('  }');
    buffer.writeln('  try {');
    buffer.writeln('    var __r = $name($callArgs);');
    buffer.writeln(
      '    if (__r && typeof __r.then === "function") {',
    );
    buffer.writeln('      __r.then(__send, function(e) { __send(null); });');
    buffer.writeln('    } else {');
    buffer.writeln('      __send(__r);');
    buffer.writeln('    }');
    buffer.writeln('  } catch (e) {');
    buffer.writeln('    __send(null);');
    buffer.writeln('  }');
    buffer.writeln('})();');

    final result = engine.evaluate(buffer.toString());
    if (result.isError) {
      throw NoStackTraceException('JS书源调用 $name 失败: ${result.stringResult}');
    }
    // evaluate() 只执行同步代码；Promise.resolve(...).then(...) 需要显式
    // 冲刷一次微任务队列，否则同步返回的 Promise 永远等不到回调。
    engine.executePendingJob();

    final value = await completer.future.timeout(
      const Duration(seconds: 30),
      onTimeout: () => null,
    );
    return JsCallResult(exists: true, value: value);
  }

  /// 把参数序列化为全局临时变量。
  ///
  /// 对应上游把参数逐个注入 ScriptableObject 的方式；复杂对象用 JSON
  /// 传递，注入前转 camelCase 键。
  void _writeArgs(StringBuffer buffer, Map<String, Object?> args) {
    for (final entry in args.entries) {
      final value = entry.value;
      if (value == null) {
        buffer.writeln('var ${entry.key} = null;');
      } else if (value is Book) {
        final json = JsonUtils.snakeToCamelKeys(value.toJson());
        buffer.writeln('var ${entry.key} = ${jsonEncode(json)};');
      } else if (value is BookChapter) {
        final json = JsonUtils.snakeToCamelKeys(value.toJson());
        buffer.writeln('var ${entry.key} = ${jsonEncode(json)};');
      } else if (value is List) {
        final list = value.map((item) {
          if (item is Book) {
            return JsonUtils.snakeToCamelKeys(item.toJson());
          }
          if (item is BookChapter) {
            return JsonUtils.snakeToCamelKeys(item.toJson());
          }
          return item;
        }).toList();
        buffer.writeln('var ${entry.key} = ${jsonEncode(list)};');
      } else if (value is num || value is bool) {
        buffer.writeln('var ${entry.key} = $value;');
      } else {
        final encoded = jsonEncode(value);
        buffer.writeln('var ${entry.key} = $encoded;');
      }
    }
  }

  bool _hasFunction(JavascriptRuntime engine, String name) {
    try {
      return engine.evaluate('typeof $name === "function"').toString() ==
          'true';
    } catch (_) {
      return false;
    }
  }

  // ==================== 读取链路便捷方法 ====================

  /// 搜索（对应上游 search 函数）
  Future<String?> search(String key, int page) async {
    // 对齐上游 JsSourceBook.kt:34 的参数名 "key"：
    // 注入的是全局变量，JS 里闭包内直接引用 `key` 的写法依赖这个名称。
    final result = await callFunction('search', {
      'key': key,
      'page': page,
    });
    return result.exists ? result.value : null;
  }

  /// 发现（对应上游 explore 函数）
  Future<String?> explore(String url, int page) async {
    final result = await callFunction('explore', {'url': url, 'page': page});
    return result.exists ? result.value : null;
  }

  /// 书籍详情（对应上游 getBookInfo 函数）
  Future<String?> getBookInfo(Book book) async {
    final result = await callFunction('getBookInfo', {'book': book});
    return result.exists ? result.value : null;
  }

  /// 目录（对应上游 getChapters 函数）
  Future<String?> getChapters(Book book) async {
    final result = await callFunction('getChapters', {'book': book});
    return result.exists ? result.value : null;
  }

  /// 正文（对应上游 getContent(chapter, book, nextChapterUrl) 函数）
  Future<String?> getContent(
    BookChapter chapter, {
    Book? book,
    String? nextChapterUrl,
  }) async {
    final result = await callFunction('getContent', {
      'chapter': chapter,
      'book': book ?? this.book,
      'nextChapterUrl': nextChapterUrl,
    });
    return result.exists ? result.value : null;
  }

  /// 批量正文（对应上游 getContentBatch(chapters, book) 函数）
  ///
  /// 上游返回值忽略，正文通过 java.cacheContent 回存；本方法保留返回值，
  /// 供调试和后续批量链路使用。
  Future<String?> getContentBatch(
    List<BookChapter> chapters, {
    Book? book,
  }) async {
    final targetBook = book ?? this.book;

    // 对应上游 JsSourceBook.getContentBatchAwait：提供批量上下文后，
    // 书源在 getContentBatch 里每处理完一章调用 java.cacheContent 回存；
    // 上游忽略返回值，本端保留返回值供调试使用。
    BatchContentContext? batchContext;
    if (targetBook != null) {
      batchContext = BatchContentContext(
        chapters: chapters,
        onSave: (chapter, content) async {
          await BookHelp.saveContent(source, targetBook, chapter, content);
          return true;
        },
      );
    }

    final result = await callFunction(
      'getContentBatch',
      {
        'chapters': chapters,
        'book': targetBook,
      },
      batchContext,
    );
    batchContext?.close();
    return result.exists ? result.value : null;
  }

  /// 批量正文并回存（对应上游 JsSourceBook.getContentBatchAwait）
  ///
  /// 返回**书源没有通过 java.cacheContent 回存的章节**，
  /// 由调用方按普通单章流程重试（与上游一致）。
  Future<List<BookChapter>> getContentBatchMissing(
    List<BookChapter> chapters, {
    Book? book,
  }) async {
    final targetBook = book ?? this.book;
    if (targetBook == null) return List<BookChapter>.of(chapters);

    final context = BatchContentContext(
      chapters: chapters,
      onSave: (chapter, content) async {
        await BookHelp.saveContent(source, targetBook, chapter, content);
        return true;
      },
    );
    try {
      await callFunction(
        'getContentBatch',
        {'chapters': chapters, 'book': targetBook},
        context,
      );
    } finally {
      context.close();
    }
    return context.missingChapters();
  }

  /// 段评统计（对应上游 getReviewSummary(chapter, book) 函数）
  Future<String?> getReviewSummary(
    BookChapter chapter, {
    Book? book,
  }) async {
    final result = await callFunction('getReviewSummary', {
      'chapter': chapter,
      'book': book ?? this.book,
    });
    return result.exists ? result.value : null;
  }

  /// 段评详情（对应上游 getReviewDetail(chapter, book, paraIndex, paraData, page) 函数）
  Future<String?> getReviewDetail(
    BookChapter chapter,
    Book book,
    int paragraphIndex,
    String paragraphData,
    int page,
  ) async {
    final result = await callFunction('getReviewDetail', {
      'chapter': chapter,
      'book': book,
      // 对齐上游 JsSourceReview.kt:92-93 的参数名
      'paraIndex': paragraphIndex,
      'paraData': paragraphData,
      'page': page,
    });
    return result.exists ? result.value : null;
  }

  /// 段评回复（对应上游
  /// getReviewReplies(chapter, book, paraIndex, paraData, reviewId, page) 函数）
  Future<String?> getReviewReplies(
    BookChapter chapter,
    Book book,
    int paragraphIndex,
    String paragraphData,
    String reviewId,
    int page,
  ) async {
    final result = await callFunction('getReviewReplies', {
      'chapter': chapter,
      'book': book,
      // 对齐上游 JsSourceReview.kt:92-93 的参数名
      'paraIndex': paragraphIndex,
      'paraData': paragraphData,
      'reviewId': reviewId,
      'page': page,
    });
    return result.exists ? result.value : null;
  }

  /// 调试用：记录 JS 调用日志
  static void logCall(String sourceUrl, String name, String? value) {
    AppLog().put('JS书源 $sourceUrl 调用 $name → ${value ?? 'null'}');
  }

  /// 数据库快捷访问（供调用方注入用）
  static AppDb get db => appDb;
}
