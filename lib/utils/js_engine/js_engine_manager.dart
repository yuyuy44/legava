/// JS引擎管理器
///
/// 管理QuickJS引擎的创建、配置和复用
///
/// 对应原项目的Rhino JavaScript引擎集成
///
/// 使用方式（异步模式 - 推荐）:
/// ```dart
/// final manager = await JsEngineManager.create();
/// final engine = await manager.createEngine('my-tag', source: bookSource);
/// final result = await engine.eval('console.log("Hello~");');
/// print(result.stdout); // "Hello~"
/// await engine.dispose();
/// await manager.dispose();
/// ```
library;

import 'dart:async';
import 'package:quickjs_engine/extensions/xhr.dart'; // enableXhr
import 'package:quickjs_engine/quickjs_engine.dart'; // JavascriptRuntime
import '../../helpers/js_bridge.dart';
import '../../helpers/js_extensions.dart';
import 'fetch_polyfill.dart';
import 'js_polyfill.dart'; // kJsPolyfillSource

/// JsExtensions 的包装类，用于实例化
class _JsExtensionsWrapper with JsExtensions {
  _JsExtensionsWrapper({dynamic source}) {
    this.source = source;
  }
}

/// JS引擎管理器
///
/// 封装flutter_js的JavascriptRuntime，自动注册JsExtensions
class JsEngineManager {
  /// 底层的JavascriptRuntime
  final JavascriptRuntime _runtime;

  /// 私有构造函数
  ///
  /// 在此启用 XMLHttpRequest 与 fetch：
  /// - `enableXhr()` 提供 XHR 能力（quickjs_engine 自带，不依赖旧包）
  /// - `fetchPolyfillJs` 是基于 XHR 的 fetch 实现。不用包的 `enableFetch()`
  ///   是因为它是**异步**的（`await rootBundle.loadString` 读
  ///   'packages/quickjs_engine/assets/js/fetch.js'），而 [createRuntime] 是
  ///   同步路径（书源规则在同步上下文里求值），没法 await。
  ///   （注：0.1.5 时 `enableFetch()` 读的是已移除的旧包 asset
  ///   'packages/flutter_js/assets/js/fetch.js'，0.1.6 已修正该路径；
  ///    即便如此仍不采用，理由就是上面的同步问题。）
  ///
  /// 注意：只能注册一次。`enableXhr()` 每次调用都会新建一个 40ms 轮询
  /// Timer，若放在 createEngine 中会随调用次数累积。
  JsEngineManager._(this._runtime);

  /// 创建底层 runtime 并完成通用配置：XMLHttpRequest + fetch
  ///
  /// 供本类以及直接使用 `getJavascriptRuntime` 的调用方复用，
  /// 保证各处的引擎能力一致（都支持 fetch）。
  ///
  /// `xhr: false` 表示不让 [getJavascriptRuntime] 去调包的 `enableFetch()`
  /// （异步读 asset，同步路径用不了）。这里改为：启用本包自带的 XHR，
  /// 再注入内联的 fetch polyfill。
  static JavascriptRuntime createRuntime() {
    final runtime = getJavascriptRuntime(
      forceJavascriptCoreOnAndroid: false,
      xhr: false,
    );
    runtime.enableXhr();
    runtime.evaluate(fetchPolyfillJs);
    return runtime;
  }

  /// 创建管理器实例
  ///
  /// 返回: JsEngineManager实例
  static Future<JsEngineManager> create() async {
    return JsEngineManager._(createRuntime());
  }

  /// 同步创建管理器实例（用于同步上下文）
  ///
  /// 注意：仅在已知 JS 引擎已初始化的情况下使用
  /// 返回: JsEngineManager实例
  static JsEngineManager createSync() {
    return JsEngineManager._(createRuntime());
  }

  /// 创建配置好的JS引擎
  ///
  /// [name] 引擎名称（用于标识）
  /// [source] 书源对象（可选，会注入到JsExtensions中）
  ///
  /// 返回: 配置好的JavascriptRuntime实例，已注册所有JsExtensions方法
  ///
  /// **注意**：本管理器持有**单个** runtime，重复调用只会重新注册桥接，
  /// 返回的是同一个实例。并发使用不同 source 时应各自创建管理器，
  /// 或直接使用 [withEngine]。
  JavascriptRuntime createEngine(String name, {dynamic source}) {
    // 创建JsExtensions实例
    final jsExt = _JsExtensionsWrapper(source: source);

    // 创建桥接并注册所有方法
    final bridge = JsBridge(_runtime, jsExt: jsExt);
    bridge.registerAllSync();

    // 补齐 QuickJS-ng 缺失的全局能力（Intl / structuredClone）。
    // 书源脚本用到它们时会抛 not defined 而整段中断，故在此统一注入。
    // 脚本内部做了存在性判断，重复求值无副作用。
    try {
      _runtime.evaluate(kJsPolyfillSource);
    } catch (_) {
      // 注入失败不应影响引擎创建
    }

    return _runtime;
  }

  /// 销毁管理器，释放底层 JS 引擎
  ///
  /// 原注释称"JavascriptRuntime没有dispose方法"是**错误的**：
  /// `JavascriptRuntime.dispose()` 是抽象方法，QuickJsRuntime2 的实现会
  /// 真正关闭引擎（`port.close()` + `close()`）。
  ///
  /// 原项目使用 Rhino 的 `Context.enter().use { }`，即每次用完即关闭；
  /// 本端若不释放，每次 `getJavascriptRuntime()` 都会新建一个 QuickJS 运行时
  /// （Android 上还分配 1MB 栈），累积造成内存增长。
  Future<void> dispose() async {
    try {
      _runtime.dispose();
    } catch (e) {
      // 部分平台实现（QuickJsRuntime）的 dispose 为空实现或抛引用泄漏异常，
      // 此处不应影响调用方流程
    }
  }

  /// 在临时引擎中执行 [block]，结束后**自动释放**引擎
  ///
  /// 对齐原项目 `Context.enter().use { }` 的"用完即关"语义，
  /// 避免调用方忘记 dispose 导致引擎堆积。
  ///
  /// ```dart
  /// final r = JsEngineManager.withEngine((engine) {
  ///   return engine.evaluate('1 + 1');
  /// }, source: bookSource);
  /// ```
  static T withEngine<T>(
    T Function(JavascriptRuntime engine) block, {
    dynamic source,
  }) {
    final manager = createSync();
    try {
      return block(manager.createEngine('withEngine', source: source));
    } finally {
      // dispose 是 async，此处不 await（同步上下文），
      // 但内部仅做资源关闭，无需等待
      // TODO: 若将来 dispose 内加入必须执行完的异步清理（如 flush 缓存、
      // 写回磁盘），需改为 await，本方法随之改为 async 并调整调用方。
      // ignore: unawaited_futures
      unawaited(manager.dispose());
    }
  }
}
