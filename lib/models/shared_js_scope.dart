/// 共享 JS 作用域 - 对应原 Android 项目的 SharedJsScope.kt
///
/// 负责：
/// - 缓存和管理共享的 JavaScript 作用域
/// - 支持 JS 库的加载和执行
/// - LRU 缓存管理（最多 16 个作用域）
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart'; // rootBundle
import 'package:path_provider/path_provider.dart';

import '../helpers/http/unified_http.dart';
import '../utils/json_extensions.dart';
import '../utils/log_utils.dart';
import '../utils/js_engine/js_engine_manager.dart';

import 'package:flutter_qjs_next/flutter_qjs.dart'; // JavascriptRuntime

import '../utils/md5_utils.dart';
import '../utils/string_extensions.dart'; // isAbsUrl

/// 共享 JS 作用域管理器（单例 object）
class SharedJsScope {
  /// 缓存文件夹
  static Directory? _cacheFolder;

  /// JS 源码缓存（key: URL 的 MD5，value: JS 源码）
  ///
  /// 带 LRU 上限：JS 库文件动辄几百 KB，若无限累积会让常驻内存持续增长。
  /// 源码同时持久化在缓存目录中，被淘汰后可重新读回，不影响功能。
  static final Map<String, String> _jsCache = {};

  /// [_jsCache] 的 LRU 访问顺序
  static final List<String> _jsCacheAccessOrder = [];

  /// JS 源码缓存条目上限
  static const int maxJsCacheSize = 64;

  /// 作用域映射（key: MD5, value: JsEngine）
  /// 使用 LRU 策略，最多缓存 16 个作用域
  static final Map<String, JsEngineManager> _scopeMap = {};

  /// LRU 访问顺序记录
  static final List<String> _accessOrder = [];

  /// 最大缓存数量
  /// 上游 SharedJsScope 是 16；本端放大到 32。
  ///
  /// 原因：上游 Rhino 的 jsLib 求值在后台线程，淘汰后重新求值不卡 UI；
  /// 本端 QuickJS 在**主 isolate 同步求值**，被淘汰的 jsLib 重新进入缓存
  /// 时要重新求值（几百 ms 级），书架几百个源远超 16，频繁互相淘汰会让
  /// 每次进新源的发现页都卡。加大上限以减少重复求值；
  /// 内存代价（每个 scope 约数 MB）在移动端可接受。
  static const int maxCacheSize = 32;

  /// 初始化
  static Future<void> init() async {
    final tempDir = await getTemporaryDirectory();
    _cacheFolder = Directory('${tempDir.path}/shareJs');

    if (!_cacheFolder!.existsSync()) {
      _cacheFolder!.createSync(recursive: true);
    }
  }

  /// 规则求值用的共享运行时（key: md5(jsLib)）
  ///
  /// 对应上游 `source.getShareScope()`：同一个源的多个 AnalyzeRule
  /// 共享同一份 jsLib 全局状态，跨解析阶段（发现/详情/目录/正文）不丢失。
  static final Map<String, JavascriptRuntime> _ruleRuntimeMap = {};

  /// [_ruleRuntimeMap] 的 LRU 访问顺序
  static final List<String> _ruleRuntimeOrder = [];

  /// 规则运行时缓存上限（上游 SharedJsScope 是 16）
  /// 上游 SharedJsScope 的 scope 缓存是 16；本端从 8 提到 16。
  ///
  /// 原因同 [_scopeMap] 的放大（见彼处注释）：本端 QuickJS 在主 isolate
  /// 同步求值 jsLib，这个缓存是**同步规则执行的主路径**（java.ajax 等
  /// 同步桥都跑在这里），上限太小会让带 jsLib 的源互相淘汰、每次进
  /// 发现页都重新求值（几百 ms 级、阻塞 UI）。835 个书源的现实下，
  /// 16 比 8 明显减少重复求值；内存代价可接受。
  static const int maxRuleRuntimeSize = 16;

  /// 每个共享运行时的锁（异步求值串行化）
  static final Map<String, Future<void>> _ruleLocks = {};

  /// 已经在「桥接就绪」状态下求值过 jsLib 的作用域
  ///
  /// jsLib 不能用 `createRuleRuntime()` 里求值：那时 `Packages` / `java` /
  /// `source` 还没注册，顶层第一句就会失败，后面所有函数定义全部丢失
  ///（典型现象：`HG_jb is not a function`）。
  /// 因此实际求值挪到 AnalyzeRule 注册完桥接之后，并用这个集合保证
  /// **每个作用域只求值一次**（重复求值会重置 jsLib 里的全局状态，
  /// 破坏「同一书源共享全局变量」的语义）。
  static final Set<String> _libEvaluated = {};

  /// 该作用域是否已经求值过 jsLib
  static bool isLibEvaluated(String key) => _libEvaluated.contains(key);

  /// 标记该作用域已求值 jsLib
  static void markLibEvaluated(String key) => _libEvaluated.add(key);

  /// 规则共享作用域的 key
  ///
  /// 对齐上游 `BaseSourceExtensions.getSharedGlobalStateKey()`：
  /// `md5(jsLib):sourceType:md5(sourceKey)` —— 同一来源的多条规则共享对象、
  /// 闭包和显式全局，不同书源/订阅即便引用同一份 jsLib 也各自保留一份状态。
  /// 不传来源信息（旧调用/测试）时退化为原来的 `md5(jsLib)`。
  static String ruleScopeKey(
    String jsLib, {
    String? sourceKey,
    String? sourceType,
  }) {
    final base = MD5Utils.md5Encode(jsLib);
    if (sourceKey == null && sourceType == null) return base;
    return MD5Utils.md5Encode('$base:${sourceType ?? ''}:${sourceKey ?? ''}');
  }

  /// 作用域 -> 其 jsLib 引用的远程 URL 集合（刷新时按链接反向失效）
  static final Map<String, Set<String>> _scopeLibUrls = {};

  /// 远程 URL -> 引用它的作用域 key 集合
  static final Map<String, Set<String>> _urlToScopeKeys = {};

  /// 已被失效但当时正在求值、待锁释放后重建的作用域
  static final Set<String> _pendingInvalidation = {};

  /// 远程 URL 的下载代数（刷新时自增，防止旧下载覆盖新缓存）
  static final Map<String, int> _downloadGeneration = {};

  /// 解析 jsLib JSON 形式里声明的远程 JS 地址（纯 JS 返回空集）
  static Set<String> libraryUrls(String? jsLib) {
    if (jsLib == null || !jsLib.trimLeft().startsWith('{')) return const {};
    final decoded = JsonExtensions.decode(jsLib);
    if (decoded is! Map) return const {};
    final urls = <String>{};
    for (final value in decoded.values) {
      if (value is String && value.trim().isNotEmpty && _isAbsUrl(value)) {
        urls.add(value);
      }
    }
    return urls;
  }

  /// 记录作用域与其远程库链接的对应关系
  static void bindScopeUrls(String scopeKey, String jsLib) {
    final urls = libraryUrls(jsLib);
    final old = _scopeLibUrls[scopeKey];
    if (old != null) {
      for (final url in old) {
        _urlToScopeKeys[url]?.remove(scopeKey);
        if (_urlToScopeKeys[url]?.isEmpty == true) {
          _urlToScopeKeys.remove(url);
        }
      }
    }
    if (urls.isEmpty) {
      _scopeLibUrls.remove(scopeKey);
      return;
    }
    _scopeLibUrls[scopeKey] = urls;
    for (final url in urls) {
      (_urlToScopeKeys[url] ??= <String>{}).add(scopeKey);
    }
  }

  /// 移除某个作用域的运行时与求值标记
  static void _disposeRuleRuntime(String key) {
    _ruleRuntimeMap.remove(key)?.dispose();
    _ruleRuntimeOrder.remove(key);
    _libEvaluated.remove(key);
    final lock = _ruleLocks.remove(key);
    if (lock != null) unawaited(lock);
  }

  /// 失效引用同一远程链接的所有作用域，使下次规则执行重新加载最新库。
  ///
  /// 对齐上游 `refreshJSLib()`：当前正在求值的规则继续使用已载入的库，
  /// 求值结束后重建；完成标记同步清理，避免重建时跳过 jsLib 求值。
  static Set<String> invalidateLibrary(String url) {
    final fileName = MD5Utils.md5Encode(url);
    _downloadGeneration[url] = (_downloadGeneration[url] ?? 0) + 1;
    _jsCache.remove(fileName);
    try {
      final folder = _cacheFolder;
      if (folder != null) {
        final file = File('${folder.path}/$fileName');
        if (file.existsSync()) file.deleteSync();
      }
    } catch (_) {
      // 磁盘缓存删除失败不阻断内存失效
    }

    final affected = <String>{...?_urlToScopeKeys[url]};
    final exact = MD5Utils.md5Encode(url);
    if (_ruleRuntimeMap.containsKey(exact) || _scopeMap.containsKey(exact)) {
      affected.add(exact);
    }
    for (final key in affected) {
      _libEvaluated.remove(key);
      _pendingInvalidation.add(key);
      if (_ruleLocks.containsKey(key)) continue;
      _disposeRuleRuntime(key);
      final scope = _scopeMap.remove(key);
      if (scope != null) unawaited(scope.dispose());
      _accessOrder.remove(key);
      _scopeLibUrls.remove(key);
      _pendingInvalidation.remove(key);
    }
    return affected;
  }

  /// 刷新 jsLib：失效本来源及所有引用同一远程链接的来源缓存，
  /// 并重新下载最新脚本，供下一次规则执行使用。
  static Future<void> refreshJSLib(String? jsLib) async {
    if (jsLib == null || jsLib.trim().isEmpty) return;
    final urls = libraryUrls(jsLib);
    for (final url in urls) {
      invalidateLibrary(url);
    }
    await prefetchRemoteJsLib(jsLib, force: urls.isNotEmpty);
  }

  /// 该共享作用域当前是否有异步求值在跑
  static bool isRuleScopeBusy(String key) {
    final lock = _ruleLocks[key];
    return lock != null;
  }

  /// 取共享运行时；已创建过才返回，否则 null（同步路径不能触发下载）
  static JavascriptRuntime? ruleRuntime(String key) {
    final runtime = _ruleRuntimeMap[key];
    if (runtime == null) return null;
    _touchRuleRuntime(key);
    return runtime;
  }

  /// 创建共享运行时：引擎 + CryptoJS（按需）+ jsLib
  ///
  /// 与 [_usePrivateRuntime] 的区别是结果会被缓存复用；
  /// 只在 jsLib 非空时调用（无 jsLib 的源不需要共享）。
  static JavascriptRuntime? createRuleRuntime(
    String jsLib, {
    String? sourceKey,
    String? sourceType,
  }) {
    final key = ruleScopeKey(
      jsLib,
      sourceKey: sourceKey,
      sourceType: sourceType,
    );
    if (_pendingInvalidation.contains(key) && !_ruleLocks.containsKey(key)) {
      _disposeRuleRuntime(key);
      final staleScope = _scopeMap.remove(key);
      if (staleScope != null) unawaited(staleScope.dispose());
      _accessOrder.remove(key);
      _scopeLibUrls.remove(key);
      _pendingInvalidation.remove(key);
    }
    bindScopeUrls(key, jsLib);
    final existing = ruleRuntime(key);
    if (existing != null) return existing;

    final runtime = JsEngineManager.createRuntime();

    final cryptoJs = _cryptoJsSource;
    if (needsCryptoJs(jsLib) && cryptoJs != null) {
      try {
        runtime.evaluate(cryptoJs);
        runtime.evaluate(cryptoJsRandomPatch);
      } catch (_) {
        // CryptoJS 求值失败不阻断
      }
    }
    // jsLib **不在这里求值**：此刻 Packages / java / source 尚未注册，
    // 顶层用到它们会立即失败并把后面的函数定义全丢掉。
    // 实际求值由 AnalyzeRule 在注册完桥接后调用
    // `SharedJsScope.markLibEvaluated()` 配合完成（见 isLibEvaluated）。

    _ruleRuntimeMap[key] = runtime;
    _touchRuleRuntime(key);
    while (_ruleRuntimeMap.length > maxRuleRuntimeSize) {
      // 必须跳过**正在被锁占用**的作用域：
      // 批量校验时同一个 jsLib 会被大量书源排队复用，若把正在求值的
      // runtime 淘汰并 dispose，后续求值会在一个已释放的引擎上跑——
      // 表现为批量校验跑到某处突然不动或直接崩。
      final idx = _ruleRuntimeOrder.indexWhere(
        (k) => !_ruleLocks.containsKey(k),
      );
      final oldest = idx >= 0
          ? _ruleRuntimeOrder.removeAt(idx)
          : _ruleRuntimeOrder.removeAt(0);
      _ruleRuntimeMap.remove(oldest)?.dispose();
      _libEvaluated.remove(oldest);
      final removedLock = _ruleLocks.remove(oldest);
      if (removedLock != null) unawaited(removedLock);
    }
    return runtime;
  }

  static void _touchRuleRuntime(String key) {
    _ruleRuntimeOrder.remove(key);
    _ruleRuntimeOrder.add(key);
  }

  /// 在共享作用域上串行执行异步求值
  ///
  /// 共享引擎的 bindings（result 等）是按实例注入的，并发求值会互相覆盖，
  /// 因此同一作用域内的异步求值必须排队。
  static Future<T> withRuleLock<T>(
    String key,
    Future<T> Function() body, {
    Duration waitTimeout = const Duration(seconds: 200),
  }) async {
    final previous = _ruleLocks[key] ?? Future<void>.value();
    final completer = Completer<void>();
    _ruleLocks[key] = completer.future;
    try {
      // 等待上一个求值释放锁**必须设上限**，否则一个卡住的书源会让后面
      // 所有任务永久排队（表现就是批量校验再也恢复不了）。
      //
      // 但这个上限必须 **≥ 单个书源的校验超时**（CheckSource.timeout，
      // 默认 180 秒）。否则共享同一 jsLib 的书源正常串行排队时，等待会被
      // 误判成超时，任务被标记为失败——用户看到的就是「卡了一会又继续」。
      await previous.timeout(waitTimeout);
    } on TimeoutException catch (_) {
      // 放弃本次求值（不执行 body）：前一个任务仍在持锁运行，
      // 此时继续跑会并发污染共享引擎的 bindings。
      // 让本次以超时失败，整批校验得以继续，卡住的书源最后会被报出来。
      if (!completer.isCompleted) completer.complete();
      throw TimeoutException('等待 JS 共享作用域超时（上一个求值卡住）', waitTimeout);
    }
    try {
      return await body();
    } finally {
      if (_ruleLocks[key] == completer.future) {
        final removed = _ruleLocks.remove(key);
        if (removed != null) unawaited(removed);
      }
      if (!completer.isCompleted) completer.complete();
      // 求值期间远程库被刷新：此时才能安全重建，确保下次使用新版本
      if (_pendingInvalidation.contains(key) && !_ruleLocks.containsKey(key)) {
        _disposeRuleRuntime(key);
        _pendingInvalidation.remove(key);
      }
    }
  }

  /// 清空规则共享运行时（切换书源 / 测试用）
  static void clearRuleRuntimes() {
    for (final runtime in _ruleRuntimeMap.values) {
      runtime.dispose();
    }
    _ruleRuntimeMap.clear();
    _ruleRuntimeOrder.clear();
    _ruleLocks.clear();
    _pendingInvalidation.clear();
    _scopeLibUrls.clear();
    _urlToScopeKeys.clear();
  }

  /// 获取作用域（同步版本）
  ///
  /// 仅返回已缓存的作用域，如果未缓存则返回 null
  /// 用于需要同步返回的场景（如 _evalJs）
  static JsEngineManager? getScopeSync(String? jsLib) {
    if (jsLib == null || jsLib.isEmpty) {
      return null;
    }

    final key = MD5Utils.md5Encode(jsLib);

    // 从缓存获取
    final scope = _scopeMap[key];

    if (scope != null) {
      // 更新访问顺序
      _updateAccessOrder(key);
    }

    return scope;
  }

  /// 同步读取已缓存的远程 jsLib 源码（内存 → 磁盘），未缓存返回 null
  ///
  /// 供同步求值路径使用：`AnalyzeRule._evalJS` 无法 await 下载，
  /// 只能复用 [prefetchRemoteJsLib] 事先落好的缓存。
  static String? getCachedJsSync(String url) {
    final fileName = MD5Utils.md5Encode(url);
    final memoryJs = _getJsCache(fileName);
    if (memoryJs != null) return memoryJs;
    try {
      final folder = _cacheFolder;
      if (folder == null) return null;
      final file = File('${folder.path}/$fileName');
      if (!file.existsSync()) return null;
      final js = file.readAsStringSync();
      if (js.isEmpty) return null;
      _putJsCache(fileName, js);
      return js;
    } catch (_) {
      return null;
    }
  }

  /// 预下载 jsLib 中声明的远程 JS（对应原项目 SharedJsScope.evaluateJsLib）
  ///
  /// jsLib 有两种形式：纯 JS 代码，或 `{"name": "代码或 http URL"}`。
  /// JSON 形式里的内联代码由调用方直接求值，远程地址则必须先下载缓存
  /// ——上游是 `runBlocking { okHttpClient.newCallStrResponse {...}.body }`，
  /// 本端同步求值路径没有等价的阻塞能力，故把下载放到异步入口。
  static Future<void> prefetchRemoteJsLib(
    String? jsLib, {
    bool force = false,
  }) async {
    if (jsLib == null || !jsLib.trimLeft().startsWith('{')) return;
    final decoded = JsonExtensions.decode(jsLib);
    if (decoded is! Map) return;

    for (final value in decoded.values) {
      if (value is! String || value.trim().isEmpty) continue;
      if (!_isAbsUrl(value)) continue;

      final fileName = MD5Utils.md5Encode(value);
      final generation = _downloadGeneration[value] ?? 0;
      if (!force && _getJsCache(fileName) != null) continue;

      final fileJs = force ? null : await _loadJsFromFile(fileName);
      if (fileJs != null && fileJs.isNotEmpty) {
        _putJsCache(fileName, fileJs);
        continue;
      }

      try {
        final response = await UnifiedHttp().get(value);
        // 下载期间发生了刷新：旧响应不能覆盖当前缓存
        if ((_downloadGeneration[value] ?? 0) != generation) continue;
        final js = response.body;
        if (js != null && js.isNotEmpty) {
          await _saveJsToFile(fileName, js);
          if ((_downloadGeneration[value] ?? 0) == generation) {
            _putJsCache(fileName, js);
          }
        } else {
          LogUtils.e('下载 jsLib 失败: $value', tag: 'SharedJsScope');
        }
      } catch (e) {
        LogUtils.e('下载 jsLib 失败: $value', tag: 'SharedJsScope', error: e);
      }
    }
  }

  /// CryptoJS 源码（惰性加载，进程内缓存）
  ///
  /// 对应上游 `assets/scripts/cryptojs.min.js`：CryptoJS 被装进**所有**
  /// 共享作用域与 JS 书源作用域，书源 jsLib / 规则里直接写
  /// `CryptoJS.MD5(...)`、`CryptoJS.AES.decrypt(...)`。
  static String? _cryptoJsSource;

  /// CryptoJS 资源路径
  static const String cryptoJsAsset = 'assets/js/crypto-js.min.js';

  /// 已加载过的 CryptoJS 源码（同步路径可用，未加载时为 null）
  static String? get cryptoJsSourceSync => _cryptoJsSource;

  /// 读取 CryptoJS 源码（首次走 rootBundle，之后走内存）
  static Future<String?> loadCryptoJs() async {
    final cached = _cryptoJsSource;
    if (cached != null) return cached;
    try {
      final js = await rootBundle.loadString(cryptoJsAsset);
      if (js.isEmpty) return null;
      _cryptoJsSource = js;
      return js;
    } catch (e) {
      LogUtils.e('加载CryptoJS失败', tag: 'SharedJsScope', error: e);
      return null;
    }
  }

  /// 判断脚本是否用到 CryptoJS（避免无谓地求值 60KB 库）
  static bool needsCryptoJs(String? script) {
    return script != null && script.isNotEmpty && script.contains('CryptoJS');
  }

  /// CryptoJS 随机数补丁
  ///
  /// 对应上游 `SECURE_RANDOM_PATCH`：QuickJS 里没有 `window.crypto`，
  /// CryptoJS 原生 WordArray.random 会直接抛
  /// "Native crypto module could not be used to get secure random number."
  /// （生成 IV / salt 时会崩）。上游改用 Java SecureRandom，本端退化为
  /// Math.random——安全性不及上游，但保证 AES/DES 等调用不中断。
  static const String cryptoJsRandomPatch = '''
    if (typeof CryptoJS !== 'undefined' && CryptoJS.lib && CryptoJS.lib.WordArray) {
      CryptoJS.lib.WordArray.random = function(nBytes) {
        var words = [];
        for (var i = 0; i < nBytes; i += 4) {
          words.push((Math.random() * 4294967296) | 0);
        }
        return CryptoJS.lib.WordArray.create(words, nBytes);
      };
    }
  ''';

  /// 把 CryptoJS 求值进引擎（对应上游 SharedJsScope.installCryptoJs）
  ///
  /// [engine] 支持 `evaluate(String)` 的引擎（JsEngine / JsEngineManager）
  static Future<bool> installCryptoJs(dynamic engine) async {
    final js = await loadCryptoJs();
    if (js == null) return false;
    try {
      engine.evaluate(js);
      engine.evaluate(cryptoJsRandomPatch);
      return true;
    } catch (e) {
      LogUtils.e('注入CryptoJS失败', tag: 'SharedJsScope', error: e);
      return false;
    }
  }

  /// 获取作用域
  ///
  /// [jsLib] JS 库代码或 JSON 配置
  /// 返回 JsEngineManager 实例
  static Future<JsEngineManager?> getScope(String? jsLib) async {
    if (jsLib == null || jsLib.isEmpty) {
      return null;
    }

    final key = MD5Utils.md5Encode(jsLib);

    // 从缓存获取
    JsEngineManager? scope = _scopeMap[key];

    if (scope == null) {
      // 创建新的作用域
      scope = await JsEngineManager.create();

      // 对齐上游：先装 CryptoJS，再执行 jsLib（jsLib 可能直接用 CryptoJS）
      await installCryptoJs(scope.createEngine('SharedJsScope-CryptoJS'));

      // 判断是 JSON 配置还是直接 JS 代码
      if (_isJsonObject(jsLib)) {
        // JSON 配置：解析并下载远程 JS 文件
        // 使用 JsonExtensions.parseJson()
        final jsMap = JsonExtensions.parseJson(jsLib);

        if (jsMap != null) {
          for (final value in jsMap.values) {
            if (value is String && _isAbsUrl(value)) {
              // 下载远程 JS 文件
              final fileName = MD5Utils.md5Encode(value);
              String? js = _getJsCache(fileName);

              if (js == null) {
                // 从缓存文件读取
                js = await _loadJsFromFile(fileName);

                if (js == null) {
                  // 从网络下载
                  try {
                    final response = await UnifiedHttp().get(value);
                    js = response.body;

                    if (js != null && js.isNotEmpty) {
                      // 保存到缓存
                      await _saveJsToFile(fileName, js);
                      _putJsCache(fileName, js);
                    } else {
                      throw Exception('下载 jsLib-$value 失败');
                    }
                  } catch (e) {
                    throw Exception('下载 jsLib-$value 失败: $e');
                  }
                }
              }

              // 执行 JS 代码
              final engine = scope.createEngine('SharedJsScope');
              engine.evaluate(js);
            }
          }
        }
      } else {
        // 直接执行 JS 代码
        final engine = scope.createEngine('SharedJsScope');
        engine.evaluate(jsLib);
      }

      // 架构说明：原项目使用 Rhino JS 引擎，调用 scope.sealObject() 密封对象
      // 防止后续修改作用域中的属性和方法，提高安全性和性能
      //
      // Flutter 中使用 QuickJS 引擎（flutter_js），不支持 sealObject() API
      // QuickJS 本身具有更好的作用域隔离和安全性，无需额外密封
      // 如需在 JS 层面冻结对象，可使用 Object.freeze()，但通常不需要

      // 添加到缓存
      _addToCache(key, scope);
    } else {
      // 更新访问顺序
      _updateAccessOrder(key);
    }

    return scope;
  }

  /// 移除作用域
  static Future<void> remove(String? jsLib) async {
    if (jsLib == null || jsLib.isEmpty) {
      return;
    }

    final key = MD5Utils.md5Encode(jsLib);
    final scope = _scopeMap.remove(key);

    if (scope != null) {
      await scope.dispose();
      _accessOrder.remove(key);
    }
    // 求值标记**无条件**清理（与 _addToCache 淘汰同理，见彼处注释）：
    // 标记的意义是「该 jsLib 已在某个活着的 scope 里求值过」，
    // scope 没了标记就必须清，否则重建 scope 时会跳过求值、丢失函数
    _libEvaluated.remove(key);
  }

  /// 清除所有缓存
  static Future<void> clear() async {
    for (final scope in _scopeMap.values) {
      await scope.dispose();
    }

    _scopeMap.clear();
    _accessOrder.clear();
    _jsCache.clear();
    _jsCacheAccessOrder.clear();
    // 清空缓存后所有作用域的 jsLib 都没了，求值标记必须一并清空，
    // 否则重建的 scope 会因 isLibEvaluated=true 跳过求值、丢失函数
    _libEvaluated.clear();
  }

  /// 读取 JS 源码缓存命中项，并将其提升为最近使用
  static String? _getJsCache(String fileName) {
    final js = _jsCache[fileName];
    if (js == null) return null;
    _jsCacheAccessOrder.remove(fileName);
    _jsCacheAccessOrder.add(fileName);
    return js;
  }

  /// 写入 JS 源码缓存，超过 [maxJsCacheSize] 时淘汰最久未使用的条目
  static void _putJsCache(String fileName, String js) {
    if (_jsCache.containsKey(fileName)) {
      _jsCache[fileName] = js;
      _jsCacheAccessOrder.remove(fileName);
      _jsCacheAccessOrder.add(fileName);
      return;
    }

    while (_jsCache.length >= maxJsCacheSize &&
        _jsCacheAccessOrder.isNotEmpty) {
      _jsCache.remove(_jsCacheAccessOrder.removeAt(0));
    }

    _jsCache[fileName] = js;
    _jsCacheAccessOrder.add(fileName);
  }

  /// 添加到缓存（LRU 策略）
  static void _addToCache(String key, JsEngineManager scope) {
    // 如果已满，移除最久未使用的
    if (_scopeMap.length >= maxCacheSize && _accessOrder.isNotEmpty) {
      // **必须跳过正在被锁占用的作用域**（与 _ruleRuntimeMap 的淘汰同理）。
      //
      // key 同为 jsLib 的 MD5，_ruleLocks 里有记录就说明正有求值在跑，
      // 此时把它 dispose，那个求值会落在已释放的引擎上——批量校验跑到
      // 第 16 个（正好触发本缓存上限）突然不动，就是这个原因。
      final idx = _accessOrder.indexWhere((k) => !_ruleLocks.containsKey(k));
      if (idx >= 0) {
        final oldestKey = _accessOrder.removeAt(idx);
        final oldestScope = _scopeMap.remove(oldestKey);
        unawaited(oldestScope?.dispose());
        // **必须同步清理求值标记**：_libEvaluated 的 key 与本缓存同源
        // （都是 jsLib 的 MD5）。只淘汰 scope 不清标记的话，该 jsLib
        // 重新进入缓存时 isLibEvaluated 仍为 true，_evalJsLibIntoRuntime
        // 会跳过求值 —— 新 scope 里没有任何 jsLib 函数，书源规则全部
        // 失败，表现就是进发现页变慢（失败重试）且结果缺失。
        // 批量校验/多书源切换很快就会超过 16 个上限，必现。
        _libEvaluated.remove(oldestKey);
      }
      // 全部都在使用中时不淘汰：宁可短暂超过上限，
      // 也不能释放一个正在求值的引擎。
    }

    _scopeMap[key] = scope;
    _accessOrder.add(key);
  }

  /// 更新访问顺序
  static void _updateAccessOrder(String key) {
    _accessOrder.remove(key);
    _accessOrder.add(key);
  }

  /// 从文件加载 JS
  static Future<String?> _loadJsFromFile(String fileName) async {
    try {
      if (_cacheFolder == null) return null;

      final file = File('${_cacheFolder!.path}/$fileName');
      if (!file.existsSync()) return null;

      return await file.readAsString();
    } catch (e) {
      return null;
    }
  }

  /// 保存 JS 到文件
  static Future<void> _saveJsToFile(String fileName, String js) async {
    try {
      if (_cacheFolder == null) return;

      final file = File('${_cacheFolder!.path}/$fileName');
      await file.writeAsString(js);

      _putJsCache(fileName, js);
    } catch (e, stackTrace) {
      LogUtils.e(
        '保存 JS 文件失败',
        tag: 'SharedJsScope',
        error: e,
        stackTrace: stackTrace,
      );
    }
  }

  /// 检查是否是 JSON 对象
  static bool _isJsonObject(String str) {
    // 使用 JsonExtensions.decode()
    final decoded = JsonExtensions.decode(str);
    return decoded is Map;
  }

  /// 检查是否是绝对 URL（对应原项目 SharedJsScope.kt Line 50: value.isAbsUrl()）
  ///
  /// 注意 http/https 前缀判断是**大小写不敏感**的（StringExtensions.kt Line 36-39）。
  static bool _isAbsUrl(String url) => url.isAbsUrl();
}
