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
import '../../constants/app_pattern.dart'; // AppPattern

/// BookSource 扩展
extension BookSourceExtensions on BookSource {
  /// 发现页分类缓存（对应原项目 exploreKindsMap）
  static final _exploreKindsCache = <String, List<ExploreKind>>{};

  /// per-source Mutex（对应原项目 mutexMap）
  /// 使用 Completer 实现简单的异步锁，防止同一书源并发执行 JS 脚本
  static final _mutexMap = <String, Completer<void>>{};

  /// ACache 实例（对应原项目 aCache）- 延迟初始化
  static ACache? _aCache;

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
  /// [onRefreshExplore] 脚本调用 java.refreshExplore() 时触发的回调
  Future<void> runExploreAction(
    String action, {
    VoidCallback? onRefreshExplore,
  }) async {
    final manager = await JsEngineManager.create();
    final engine = manager.createEngine('explore_action_$bookSourceUrl', source: this);

    final bridge = JsBridge(engine, jsExt: this);
    bridge.registerAllSync();
    JsPackages.registerTo(bridge);

    // java.refreshExplore()
    bridge.register('javaRefreshExplore', (args) {
      try {
        onRefreshExplore?.call();
      } catch (e) {
        // 回调异常不应中断脚本
      }
      return true;
    });
    // source.setVariable()（getVariable 为同步方法，直接内联当前值）
    //
    // 必须捕获异常：setVariable 会写缓存数据库，一旦异常会沿 JS 桥接
    // 向外抛出，导致整个 action 中断、界面无响应。
    bridge.register('sourceSetVariable', (args) {
      try {
        if (args is List && args.isNotEmpty) {
          setVariable(args[0]?.toString());
        }
      } catch (e) {
        // 写入失败不应中断脚本
      }
      return true;
    });

    engine.evaluate(JsPackages.jsSource);
    engine.evaluate(
      'var java = { refreshExplore: function() { return javaRefreshExplore(); } };'
      'var source = {'
      '  getVariable: function() { return ${jsonEncode(getVariable())}; },'
      '  setVariable: function(v) { return sourceSetVariable(v); }'
      '};',
    );

    // jsLib：action 常调用其中定义的函数（如七猫源的各项 qm* 辅助）
    final lib = jsLib;
    if (lib != null && lib.trim().isNotEmpty) {
      try {
        engine.evaluate(lib);
      } catch (e) {
        // jsLib 求值失败不阻断 action
      }
    }

    try {
      engine.evaluate(action);
    } finally {
      await manager.dispose();
    }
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
          if (cachedRuleStr == null || cachedRuleStr.trim().isEmpty) {
            // 执行 JS 脚本（对应原项目 Line 60-68）
            final jsStr = exploreUrl.startsWith('@')
                ? exploreUrl.substring(4)
                : exploreUrl.substring(4, exploreUrl.lastIndexOf('<'));

            // 使用带 jsLib 的作用域执行 JS。
            //
            // 原先直接 JsEngineManager.create()，拿不到书源的 jsLib，
            // 于是发现页脚本里由 jsLib 提供的函数/变量（如七猫源的 QM_TAGS、
            // qmTag()）全部未定义，脚本执行失败、发现页为空。
            // 这里改用 SharedJsScope（内部已求值 jsLib）。
            final manager = await JsEngineManager.create();
            final engine = manager.createEngine('explore_$bookSourceUrl');

            // jsLib 必须在**同一个引擎**里求值：
            // SharedJsScope 会把 jsLib 求值到它自己的引擎中，
            // 而不同引擎不共享全局变量，于是发现页脚本访问
            // jsLib 定义的 QM_TAGS 会报 "ReferenceError: QM_TAGS is not defined"。
            final bridge = JsBridge(engine, jsExt: this);
            bridge.registerAllSync();
            // 七猫等书源的 jsLib 还用到 Packages.java.*（如 MessageDigest）
            JsPackages.registerTo(bridge);
            engine.evaluate(JsPackages.jsSource);

            final lib = jsLib;
            if (lib != null && lib.trim().isNotEmpty) {
              try {
                engine.evaluate(lib);
              } catch (e) {
                // jsLib 求值失败不应阻断后续脚本
              }
            }

            // 注入 source：发现页脚本普遍通过 source.getVariable() 读取
            // 自定义变量（如七猫源开头的 JSON.parse(source.getVariable())）。
            // getVariable() 为同步方法，可直接内联其当前值。
            final variable = getVariable();
            engine.evaluate(
              'var source = {'
              ' getVariable: function() { return ${jsonEncode(variable)}; },'
              ' setVariable: function(v) { return v; }'
              '};',
            );

            final result = engine.evaluate(jsStr);
            ruleStr = result.stringResult.trim();
            await manager.dispose();

            // 保存到 ACache（对应原项目 Line 68）
            await aCache.put(exploreKindsKey, ruleStr);
          } else {
            ruleStr = cachedRuleStr;
          }
        }

        // 5. 解析分类（对应原项目 Line 71-80）
        if (_isJsonArray(ruleStr)) {
          // JSON 数组格式
          // 对应原项目: GSON.fromJsonArray<ExploreKind>(ruleStr).getOrThrow()
          final List<dynamic> jsonList = jsonDecode(ruleStr);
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
