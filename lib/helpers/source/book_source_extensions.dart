/// BookSource 扩展方法 - 对应原 Android 项目的 BookSourceExtensions.kt
///
/// 提供发现页分类解析等辅助功能
library;

import 'dart:async'; // Completer
import 'dart:convert';

import 'package:flutter/foundation.dart'; // VoidCallback
import 'package:crypto/crypto.dart'; // MD5

import '../../data/entities/book_source.dart';
import '../../data/entities/book_source_part.dart';
import '../../data/entities/rule/explore_kind.dart';
import '../../utils/a_cache.dart'; // ACache
import '../../utils/js_engine/js_engine_manager.dart'; // JsEngineManager
import '../../helpers/js_bridge.dart'; // JsBridge
import '../../helpers/js_packages.dart'; // JsPackages（Packages.java.* 兼容层）
import '../../constants/app_log.dart'; // AppLog
import '../../constants/app_pattern.dart'; // AppPattern
import '../cache_manager.dart'; // cachePutSync
import '../http/cookie_store.dart'; // cookieStore

import 'package:flutter_qjs_next/flutter_qjs.dart'; // JavascriptRuntime

import '../../models/analyze_rule/java_bindings.dart'; // kJavaObjectScript

/// 书源的持久 JS 作用域（对应原项目 Rhino 的 source.getShareScope()）
///
/// 发现页脚本与按钮 action 共用同一引擎，脚本定义的全局变量得以留存。
class _ExploreScope {
  final JsEngineManager manager;
  final JavascriptRuntime engine;
  final JsBridge bridge;

  /// java.refreshExplore() 的回调
  ///
  /// 桥接方法用引擎的 onMessage 注册，重复注册同名方法不一定生效，
  /// 故只在创建作用域时注册一次，回调内容通过此字段替换。
  VoidCallback? onRefreshExplore;

  _ExploreScope(this.manager, this.engine, this.bridge);
}

/// BookSource 扩展
extension BookSourceExtensions on BookSource {
  /// 发现页分类缓存（对应原项目 exploreKindsMap）
  static final _exploreKindsCache = <String, List<ExploreKind>>{};

  /// per-source Mutex（对应原项目 mutexMap）
  /// 使用 Completer 实现简单的异步锁，防止同一书源并发执行 JS 脚本
  static final _mutexMap = <String, Completer<void>>{};

  /// ACache 实例（对应原项目 aCache）- 延迟初始化
  static ACache? _aCache;

  /// 每个书源的持久 JS 作用域（对应原项目 source.getShareScope()）
  ///
  /// 原项目用 Rhino 的共享作用域：**发现页脚本与按钮 action 在同一作用域
  /// 中执行**，脚本定义的全局变量（如控制频道的 `c`）会一直留存；按钮的
  /// action 修改它，再次执行脚本就按新状态产出不同结果（例如只列当前频道的
  /// 标签），这正是发现页「分层」交互的基础。
  ///
  /// 原先每次执行都新建引擎并在结束后 dispose，全局变量全部丢失，
  /// 于是点击按钮后重新生成的分类与之前完全一样。
  ///
  /// 按书源缓存，保留最近 8 个，避免引擎无限堆积。
  static final Map<String, _ExploreScope> _exploreScopes = {};

  /// 获取（必要时创建）本书源的持久 JS 作用域
  Future<_ExploreScope> _getExploreScope() async {
    final cached = _exploreScopes[bookSourceUrl];
    if (cached != null) {
      // 刷新 JsExtensions 的 source 引用：书源可能刚被编辑（headers / 并发率），
      // 而作用域按 URL 缓存、会长期存活。不刷新时 java.ajax / java.getTag /
      // Debug.log 仍指向旧的 BookSource 实例。
      cached.bridge.jsExt.source = this;
      return cached;
    }

    while (_exploreScopes.length >= 8) {
      final oldestKey = _exploreScopes.keys.first;
      final old = _exploreScopes.remove(oldestKey);
      if (old != null) {
        await old.manager.dispose();
      }
    }

    // 让 JsExtensions 知道「当前书源」。
    //
    // `source` 是 JsExtensions 的运行时字段，默认 null。不赋值时：
    // - java.toast / java.longToast 的 tag 取不到 → 提示变成「: 消息」或兜底「js」
    // - java.ajax 构造 AnalyzeUrl 时 source 为 null → 不带书源 headers / Cookie
    // - Debug.log 的来源书源为空
    // 上游 Rhino 里 JsExtensions 就是书源实例本身（getSource() 返回 this），
    // 故这里绑定到自身。
    source = this;
    final manager = await JsEngineManager.create();
    final engine = manager.createEngine('explore_$bookSourceUrl', source: this);
    final bridge = JsBridge(engine, jsExt: this);
    bridge.registerAllSync();
    // 七猫等书源的 jsLib 用到 Packages.java.*（如 MessageDigest）
    JsPackages.registerTo(bridge);

    // 自定义变量必须**实时**读取：作用域是长期存活的，
    // 若把当前值内联进脚本，之后变量变化脚本永远看不到。
    bridge.register('sourceGetVariable', (args) => getVariable());
    bridge.register('sourceSetVariable', (args) {
      try {
        if (args is List && args.isNotEmpty) {
          final v = args[0]?.toString();
          if (v != null) {
            cachePutSync('sourceVariable_${getKey()}', v);
          }
        }
      } catch (_) {
        // 写入失败不阻断脚本
      }
      return true;
    });
    final scope = _ExploreScope(manager, engine, bridge);
    bridge.register('javaRefreshExplore', (args) {
      try {
        scope.onRefreshExplore?.call();
      } catch (_) {
        // 回调异常不应中断脚本
      }
      return true;
    });
    // java.put / java.get：书源用它们保存跨次执行的状态（如当前频道）。
    // AnalyzeUrl 与 AnalyzeRule 的作用域都提供了这两个方法，
    // 发现页作用域原先只有 refreshExplore，脚本调用会报 not a function。
    bridge.register('javaPut', (args) {
      if (args is List && args.length >= 2) {
        try {
          return put(args[0].toString(), args[1].toString());
        } catch (_) {
          return '';
        }
      }
      return '';
    });
    bridge.register('javaGet', (args) {
      if (args is List && args.isNotEmpty) {
        try {
          return get(args[0].toString());
        } catch (_) {
          return '';
        }
      }
      return '';
    });

    // 共享 java 绑定里引用了若干依赖「当前规则上下文」的方法
    //（getString/getElements/webView/cookie 等，由 AnalyzeRule 注册）。
    // 发现页脚本没有这些上下文，若不注册，脚本一旦调用就会抛
    // “xxx is not defined” 并中断整个发现页生成。
    // 这里注册安全兜底：返回空值而不是让脚本崩溃。
    for (final name in <String>[
      'javaGetString',
      'webView',
      'webViewAsync',
      'javaReGetBook',
      'javaRefreshTocUrl',
    ]) {
      bridge.register(name, (args) => '');
    }
    for (final name in <String>['javaGetStringList', 'javaGetElements']) {
      bridge.register(name, (args) => <dynamic>[]);
    }
    // java.getElement 返回的是单个对象（不是列表），兜底给 null：
    // 原项目 getElement 求不到时同样返回 null。
    bridge.register('javaGetElement', (args) => null);
    bridge.register('javaSetContent', (args) => true);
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

    engine.evaluate(JsPackages.jsSource);
    // 与规则求值共用同一份 java 绑定：原项目注入的是 JsExtensions 实例，
    // 发现页脚本同样能调用 java.ajax / java.md5Encode / java.htmlFormat 等。
    // 此前这里只有 refreshExplore/put/get，脚本用到其余方法会静默失败。
    engine.evaluate(kJavaObjectScript);
    // source 变量：原项目注入的是书源实体本身（JsExtensions.getSource()），
    // 书源可访问 put/get、书源属性、getUserAgent 等。
    // 早期只提供了 getVariable/setVariable，其余调用会静默失败。
    bridge.register('sourcePut', (args) {
      if (args is List && args.length >= 2) {
        return put(args[0].toString(), args[1].toString());
      }
      return '';
    });
    bridge.register('sourceGet', (args) {
      if (args is List && args.isNotEmpty) {
        return get(args[0].toString());
      }
      return '';
    });
    engine.evaluate(
      'var source = {'
      '  getVariable: function() { return sourceGetVariable(); },'
      '  setVariable: function(v) { return sourceSetVariable(v); },'
      // 上游 BaseSource.putVariable 与 setVariable 是同一套存储
      //（`sourceVariable_<key>`），都是从新版本开始推荐的方法名；
      // 缺了它，用 putVariable 写的书源一调用就 TypeError。
      '  putVariable: function(v) { return sourceSetVariable(v); },'
      '  put: function(k, v) { return sourcePut(k, v); },'
      '  get: function(k) { return sourceGet(k); },'
      '  bookSourceUrl: ${jsonEncode(bookSourceUrl)},'
      '  bookSourceName: ${jsonEncode(bookSourceName)},'
      '  bookSourceGroup: ${jsonEncode(bookSourceGroup ?? "")},'
      '  bookSourceType: ${jsonEncode(bookSourceType)},'
      '  getKey: function() { return ${jsonEncode(bookSourceUrl)}; }'
      '};',
    );

    // jsLib 必须在**同一个引擎**里求值：不同引擎不共享全局变量，
    // 否则脚本访问 jsLib 定义的 QM_TAGS / qmTag() 会报 not defined。
    final lib = jsLib;
    if (lib != null && lib.trim().isNotEmpty) {
      try {
        engine.evaluate(lib);
      } catch (_) {
        // jsLib 求值失败不应阻断后续脚本
      }
    }

    _exploreScopes[bookSourceUrl] = scope;
    return scope;
  }

  /// 销毁本书源的持久 JS 作用域
  ///
  /// jsLib / exploreUrl 变更后必须调用，否则脚本会用旧环境执行。
  Future<void> disposeExploreScope() async {
    final scope = _exploreScopes.remove(bookSourceUrl);
    if (scope != null) {
      await scope.manager.dispose();
    }
  }

  /// 获取 ACache 实例
  static Future<ACache> _getACache() async {
    _aCache ??= await ACache.get(cacheName: 'explore');
    return _aCache!;
  }

  /// 执行发现页按钮的 action 脚本
  ///
  /// 部分书源的发现项不是链接，而是 `type: 'button'` 的按钮，
  /// 点击时执行一段 JS（如切换频道、展开分组、设置筛选条件），
  /// 脚本里会通过 `source.setVariable()` 保存状态，
  /// 并调用 `java.refreshExplore()` 请求重新生成发现页。
  ///
  /// [action] 待执行的 JS
  /// [buttonName] 按钮标题，仅用于出错日志（对应上游 `ExploreUI Button $name`）
  /// [onRefreshExplore] 脚本调用 java.refreshExplore() 时触发的回调
  Future<void> runExploreAction(
    String action, {
    String? buttonName,
    Map<String, String>? infoMap,
    VoidCallback? onRefreshExplore,
  }) async {
    // 与发现页脚本共用**同一个持久作用域**：按钮改的是脚本里的全局变量
    // （如 c），只有在同一作用域中，重新执行脚本时才能看到改动。
    final scope = await _getExploreScope();
    final engine = scope.engine;

    scope.onRefreshExplore = onRefreshExplore;

    // 注入 infoMap：上游 ExploreAdapter 用一个共享 Map，select/toggle/text
    // 选中后写入「标题 -> 值」，action 里通过 `infoMap['标题']` 读取
    //（苹果聚合源的接口切换就是这个机制）。每次执行前重新注入，
    // 保证 action 拿到的是最新取值。
    try {
      engine.evaluate(
        'var infoMap = ${jsonEncode(infoMap ?? const <String, String>{})};',
      );
    } catch (_) {
      // 注入失败不阻断 action
    }

    // 直接执行 action，不做任何变量注入。
    //
    // 曾一度把 c 预置为「自定义变量」并回写，这是错的：
    // source.getVariable() 是用户填写的自定义变量，与发现页的频道状态无关，
    // 该处并未填写；回写反而会凭空生成一个用户没设置的自定义变量。
    // c 是脚本自己的全局变量，由脚本定义。
    final result = engine.evaluate(action);

    // 上游 ExploreAdapter.evalButtonClick 用 try/catch 把脚本异常写进
    // AppLog("ExploreUI Button $name JavaScript error")；QuickJS 的 JS
    // 异常不抛 Dart 异常，而是作为错误结果返回，这里等价补上，
    // 否则按钮点了没反应且没有任何日志（极难排查）。
    if (result.isError) {
      AppLog().put(
        'ExploreUI Button ${buttonName ?? action} JavaScript error\n'
        '${result.stringResult}',
      );
    }

    // 注意：这里**不能** dispose 作用域，
    // 否则脚本里的全局变量（含刚改过的 c）会随之丢失。
  }

  /// 求值发现页控件的 `viewName`（动态显示名）
  ///
  /// 对应上游 `ExploreAdapter.evalUiJs`：在书源的持久作用域里执行表达式，
  /// 结果作为控件文案（例如 159txt 的「线路: m.159txt.com」）。
  /// 求值失败返回 null，由调用方回退到 title。
  Future<String?> evalExploreUiJs(String js) async {
    try {
      final scope = await _getExploreScope();
      final result = scope.engine.evaluate(js);
      if (result.isError) return null;
      final text = result.stringResult.trim();
      return text.isEmpty ? null : text;
    } catch (_) {
      return null;
    }
  }

  /// 把 JS 错误文本转成一句简短的中文提示
  ///
  /// 原项目把 `ERROR:${localizedMessage}` 直接作为分类标题，
  /// 但本端拿到的是含堆栈的完整文本，直接展示既不美观也看不懂。
  /// 这里只取错误类型，给出简短说明；完整内容仍可通过点击标签查看。
  static String _friendlyErrorTitle(String errorText) {
    final t = errorText.trim();
    final m = RegExp(
      r'(ReferenceError|TypeError|SyntaxError|RangeError|EvalError|URIError)',
    ).firstMatch(t);
    final type = m?.group(1);
    switch (type) {
      case 'ReferenceError':
        return '发现脚本引用了未定义的变量或函数';
      case 'SyntaxError':
        return '发现脚本存在语法错误';
      case 'TypeError':
        return '发现脚本调用了不存在的方法或属性';
      case 'RangeError':
        return '发现脚本执行越界';
      case 'EvalError':
      case 'URIError':
        return '发现脚本执行出错';
      default:
        // 未识别类型时取首行，避免把整段堆栈铺在界面上
        final firstLine = t.split('\n').first.trim();
        return firstLine.isEmpty ? '发现脚本执行失败' : firstLine;
    }
  }

  /// 判断字符串是否为 JS 执行错误
  ///
  /// JS 脚本出错时，引擎并不会抛异常，而是把错误文本作为结果返回。
  /// 若把它当作正常的发现页内容，就会被解析成 `ERROR:...` 分类并长期缓存。
  static bool looksLikeJsError(String s) {
    final t = s.trim();
    if (t.isEmpty) return true;
    if (t.startsWith('ERROR:')) return true;
    return RegExp(
          r'(?:^|\W)(ReferenceError|TypeError|SyntaxError|RangeError|EvalError|URIError)',
        ).hasMatch(t) ||
        t.contains(' is not defined') ||
        t.contains('未定义');
  }

  /// 获取探索分类的缓存键（对应原项目 getExploreKindsKey Line 29-31）
  String _getExploreKindsKey() {
    // 使用 MD5(bookSourceUrl + exploreUrl) 作为 key
    final input = '$bookSourceUrl$exploreUrl';
    final bytes = utf8.encode(input);
    final digest = md5.convert(bytes);
    return digest.toString();
  }

  /// 获取发现页分类列表
  ///
  /// 对应原项目: BookSourceExtensions.kt Line 41-89 (exploreKinds 函数)
  ///
  /// 返回: 分类列表
  Future<List<ExploreKind>> exploreKinds() async {
    final exploreKindsKey = _getExploreKindsKey();

    // 1. 检查内存缓存（对应原项目 Line 43）
    if (_exploreKindsCache.containsKey(exploreKindsKey)) {
      return _exploreKindsCache[exploreKindsKey]!;
    }

    final exploreUrl = this.exploreUrl;
    // 对应原项目: if (exploreUrl.isNullOrBlank())
    if (exploreUrl == null || exploreUrl.trim().isEmpty) {
      return [];
    }

    // 2. 获取 per-source Mutex（对应原项目 Line 48）
    // 使用 Completer 实现简单的异步锁，防止同一书源并发执行 JS 脚本
    final existingLock = _mutexMap[bookSourceUrl];
    final myLock = Completer<void>();
    _mutexMap[bookSourceUrl] = myLock;
    if (existingLock != null) {
      await existingLock.future;
    }

    try {
      // 3. 双检查：可能在等待锁期间已被其他调用填充缓存
      // 对应原项目 Line 50（第二次检查，带锁）
      if (_exploreKindsCache.containsKey(exploreKindsKey)) {
        return _exploreKindsCache[exploreKindsKey]!;
      }

      // 对应原项目: val kinds = arrayListOf<ExploreKind>()
      final kinds = <ExploreKind>[];

      // 对应原项目 withContext(Dispatchers.IO) { runCatching { ... }.onFailure { ... } }
      try {
        var ruleStr = exploreUrl;

        // 4. 检查是否为 JS 脚本格式（对应原项目 Line 55-70）
        if (exploreUrl.toLowerCase().startsWith('<js>') ||
            exploreUrl.toLowerCase().startsWith('@js:')) {
          // 从 ACache 获取缓存（对应原项目 Line 58）
          final aCache = await _getACache();
          String? cachedRuleStr = await aCache.getAsString(exploreKindsKey);

          // 对应原项目: if (ruleStr.isNullOrBlank())
          //
          // 额外条件：缓存内容若是一个错误（此前失败时被写入），
          // 也应视为无效并重新执行，让修复能够生效。
          if (cachedRuleStr == null ||
              cachedRuleStr.trim().isEmpty ||
              looksLikeJsError(cachedRuleStr)) {
            // 执行 JS 脚本（对应原项目 Line 60-68）
            final jsStr = exploreUrl.startsWith('@')
                ? exploreUrl.substring(4)
                : exploreUrl.substring(4, exploreUrl.lastIndexOf('<'));

            // 使用本书源的**持久作用域**执行（internal: _getExploreScope）。
            // 作用域内已求值 jsLib、Packages 与 source/java 绑定，
            // 且与按钮 action 共享全局变量 —— 这是发现页按频道分层的前提。
            final scope = await _getExploreScope();
            final engine = scope.engine;

            final result = engine.evaluate(jsStr);
            ruleStr = result.stringResult.trim();
            // 不 dispose：脚本定义的全局变量（如 c）必须留存，
            // 否则按钮切换频道后重新执行脚本时状态已被清空。

            // 不要把错误结果写入缓存。
            // 否则即使后续修好了脚本/环境，仍会一直读到缓存里的旧错误，
            // 表现为「发现页分类始终显示错误信息」，极易误导排查方向。
            if (!result.isError && !looksLikeJsError(ruleStr)) {
              await aCache.put(exploreKindsKey, ruleStr);
            }
          } else {
            ruleStr = cachedRuleStr;
          }
        }

        // 5. 解析分类（对应原项目 Line 71-80）
        //
        // 脚本执行出错时，引擎不抛异常而是把错误文本作为结果返回。
        // 若不拦截，这段含换行的错误会被下面的字符串格式分支按 \n 切成
        // 多个「分类」，界面上出现一堆 ReferenceError / at <eval> 之类的标签，
        // 完全不可用。
        //
        // 对应原项目 Line 81-84：kinds.add(ExploreKind("ERROR:${msg}", stack))，
        // 即标题只给简短提示，完整堆栈放到 url，由界面点击后弹窗展示。
        if (looksLikeJsError(ruleStr)) {
          kinds.add(
            ExploreKind(
              title: 'ERROR:${_friendlyErrorTitle(ruleStr)}',
              url: ruleStr,
            ),
          );
        } else if (_isJsonArray(ruleStr)) {
          // JSON 数组格式
          // 对应原项目: GSON.fromJsonArray<ExploreKind>(ruleStr).getOrThrow()
          final List<dynamic> jsonList =
              _decodeExploreJson(ruleStr) as List<dynamic>;
          for (final item in jsonList) {
            if (item is Map<String, dynamic>) {
              final kind = ExploreKind.fromJson(item);
              kinds.add(kind);
            } else if (item is String) {
              kinds.add(ExploreKind(title: item));
            }
          }
        } else {
          // 字符串格式：title1::url1&&title2::url2
          // 对应原项目: ruleStr.split("(&&|\n)+".toRegex()).forEach { kindStr -> ... }
          final kindStrs = ruleStr.split(AppPattern.exploreKindSplitRegex);
          for (final kindStr in kindStrs) {
            // 对应原项目: 不跳过空字符串，直接解析
            final kindCfg = kindStr.split('::');
            final title = kindCfg.first;
            final url = kindCfg.length > 1 ? kindCfg[1] : null;
            kinds.add(ExploreKind(title: title, url: url));
          }
        }
      } catch (e, stackTrace) {
        // 对应原项目: .onFailure { kinds.add(ExploreKind("ERROR:${it.localizedMessage}", it.stackTraceToString())) }
        // 注意: 追加到已有 kinds 列表，不替换
        // url 字段放置完整堆栈信息,便于调试(对齐原项目 stackTraceToString)
        kinds.add(ExploreKind(title: 'ERROR:$e', url: stackTrace.toString()));
      }

      // 6. 保存到内存缓存（对应原项目 Line 86）
      _exploreKindsCache[exploreKindsKey] = kinds;

      return kinds;
    } finally {
      // 7. 释放锁
      myLock.complete();
      if (_mutexMap[bookSourceUrl] == myLock) {
        _mutexMap.remove(bookSourceUrl);
      }
    }
  }

  /// 获取发现页分类的 JSON 格式
  ///
  /// 对应原项目: BookSourceExtensions.kt Line 107-112 (exploreKindsJson 函数)
  ///
  /// 返回: JSON 字符串
  Future<String> exploreKindsJson() async {
    final exploreKindsKey = _getExploreKindsKey();

    // 1. 从 ACache 获取（对应原项目 Line 109）
    final aCache = await _getACache();
    final cachedStr = await aCache.getAsString(exploreKindsKey);

    if (cachedStr != null && cachedStr.isNotEmpty && _isJsonArray(cachedStr)) {
      return cachedStr;
    }

    // 2. 如果 exploreUrl 本身就是 JSON 数组，直接返回（对应原项目 Line 110）
    final exploreUrl = this.exploreUrl;
    if (exploreUrl != null &&
        exploreUrl.isNotEmpty &&
        _isJsonArray(exploreUrl)) {
      return exploreUrl;
    }

    return '';
  }

  /// 清除发现页分类缓存
  ///
  /// 对应原项目: BookSourceExtensions.kt Line 99-105 (clearExploreKindsCache 函数)
  Future<void> clearExploreKindsCache() async {
    final exploreKindsKey = _getExploreKindsKey();

    // 1. 清除 ACache 缓存（对应原项目 Line 102）
    final aCache = await _getACache();
    await aCache.remove(exploreKindsKey);

    // 2. 清除内存缓存（对应原项目 Line 103）
    _exploreKindsCache.remove(exploreKindsKey);
  }

  /// 判断字符串是否为 JSON 数组
  ///
  /// 对应原项目: StringExtensions.kt Line 62-66
  /// ```kotlin
  /// fun String?.isJsonArray(): Boolean =
  ///     this?.run {
  ///         val str = this.trim()
  ///         str.startsWith("[") && str.endsWith("]")
  ///     } ?: false
  /// ```
  static bool _isJsonArray(String str) {
    final trimmed = str.trim();
    return trimmed.startsWith('[') && trimmed.endsWith(']');
  }

  /// 宽松解析 explore_url 的 JSON 数组
  ///
  /// 上游用 Gson 解析，`JsonReader` 默认 lenient：字符串字面量里出现
  /// **未转义的换行/制表符**也能读。书源作者经常把 `@js:` 多行脚本
  /// 直接写进 JSON 的 url 字段（导出时换行没转义），严格 jsonDecode
  /// 会抛 `FormatException: Unexpected character`，整个发现页只剩
  /// 一个 ERROR 项。
  ///
  /// 先按严格模式解析；失败再把字符串字面量里的控制字符转义后重试。
  static dynamic _decodeExploreJson(String raw) {
    try {
      return jsonDecode(raw);
    } on FormatException {
      return jsonDecode(_escapeControlCharsInStrings(raw));
    }
  }

  /// 把 JSON 字符串字面量里的裸 \n / \r / \t 转成转义序列
  ///
  /// 只处理双引号内部，且跳过已经转义的字符（`\"`、`\\`），
  /// 结构部分（括号、逗号、键名）原样保留。
  static String _escapeControlCharsInStrings(String source) {
    final out = StringBuffer();
    var inString = false;
    var escaped = false;
    for (var i = 0; i < source.length; i++) {
      final ch = source[i];
      if (inString) {
        if (escaped) {
          escaped = false;
          out.write(ch);
          continue;
        }
        if (ch == r'\') {
          escaped = true;
          out.write(ch);
          continue;
        }
        if (ch == '"') {
          inString = false;
          out.write(ch);
          continue;
        }
        switch (ch) {
          case '\n':
            out.write(r'\n');
          case '\r':
            out.write(r'\r');
          case '\t':
            out.write(r'\t');
          default:
            out.write(ch);
        }
      } else {
        if (ch == '"') inString = true;
        out.write(ch);
      }
    }
    return out.toString();
  }
}

/// BookSourcePart 扩展方法 - 对应原项目 BookSourceExtensions.kt 中的 BookSourcePart 扩展
///
/// 原项目在 BookSourceExtensions.kt 中为 BookSourcePart 定义了三个扩展方法:
/// - `exploreKinds()` (Line 37-39): 委托给 `getBookSource()!!.exploreKinds()`
/// - `clearExploreKindsCache()` (Line 91-97): 委托给 BookSource 的清理逻辑
/// - `getExploreKindsKey()` (Line 33-35, private): 委托给 BookSource 的同名私有方法
///
/// Flutter 实现说明:
/// - `exploreKinds()` 和 `clearExploreKindsCache()` 直接委托给对应的 BookSource 方法,
///   功能等价于原项目(原项目 clearExploreKindsCache 内部也是通过 exploreKindsKey
///   操作 aCache 和 exploreKindsMap,与 BookSource.clearExploreKindsCache 完全一致)
/// - 私有 `getExploreKindsKey()` 不单独实现,因为已被 clearExploreKindsCache 的
///   委托调用隐式覆盖(对齐原项目的私有可见性,不暴露额外 API)
extension BookSourcePartExtensions on BookSourcePart {
  /// 获取发现页分类列表
  ///
  /// 对应原项目: BookSourceExtensions.kt Line 37-39
  /// ```kotlin
  /// suspend fun BookSourcePart.exploreKinds(): List<ExploreKind> {
  ///     return getBookSource()!!.exploreKinds()
  /// }
  /// ```
  ///
  /// 委托给 [BookSource.exploreKinds]。
  ///
  /// 对齐原项目 `!!` 语义: 若 `getBookSource()` 返回 null 抛异常
  /// (BookSourcePart 来自数据库视图,对应 BookSource 应存在)
  Future<List<ExploreKind>> exploreKinds() async {
    final source = await getBookSource();
    if (source == null) {
      throw StateError('BookSource not found for url: $bookSourceUrl');
    }
    return source.exploreKinds();
  }

  /// 求值发现页控件的 `viewName`（动态显示名），委托给 [BookSource.evalExploreUiJs]
  Future<String?> evalExploreUiJs(String js) async {
    final source = await getBookSource();
    if (source == null) return null;
    return source.evalExploreUiJs(js);
  }



  /// 清除发现页分类缓存
  ///
  /// 对应原项目: BookSourceExtensions.kt Line 91-97
  /// ```kotlin
  /// suspend fun BookSourcePart.clearExploreKindsCache() {
  ///     withContext(Dispatchers.IO) {
  ///         val exploreKindsKey = getExploreKindsKey()
  ///         aCache.remove(exploreKindsKey)
  ///         exploreKindsMap.remove(exploreKindsKey)
  ///     }
  /// }
  /// ```
  ///
  /// 原项目通过私有 `getExploreKindsKey()` (委托 `getBookSource()!!.getExploreKindsKey()`)
  /// 获取缓存键后操作 aCache 和 exploreKindsMap。这与 [BookSource.clearExploreKindsCache]
  /// 的实现完全一致(同一 exploreKindsKey、同一 aCache、同一 exploreKindsMap),
  /// 因此这里直接委托给 `BookSource.clearExploreKindsCache()`。
  Future<void> clearExploreKindsCache() async {
    final source = await getBookSource();
    if (source == null) {
      throw StateError('BookSource not found for url: $bookSourceUrl');
    }
    return source.clearExploreKindsCache();
  }
}
