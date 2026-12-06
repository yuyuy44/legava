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

import 'package:flutter_qjs_next/flutter_qjs.dart'; // JavascriptRuntime, JsWebApis

import '../../helpers/js_bridge.dart';
import '../../helpers/js_extensions.dart';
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

  /// 当前 runtime 上注册的桥；关闭引擎时一并释放句柄表。
  JsBridge? _bridge;

  /// 私有构造函数
  ///
  /// 引擎能力（fetch 等 Web API）由 `getJavascriptRuntime` 的 `webApis`
  /// 参数同步注入，不需要再手工 `enableXhr()` + 注入 fetch polyfill。
  ///
  /// 历史说明：此前用 `quickjs_engine`，它自带的 `enableFetch()` 是异步的
  ///（`await rootBundle.loadString` 读 asset），而这里是同步路径（书源规则
  /// 在同步上下文求值，没法 await），所以绕道「XHR + 手写 fetch polyfill」，
  /// 还附带一个每次创建 runtime 都会新建的 40ms 轮询 Timer。
  /// 换成 `flutter_qjs_next` 后 `webApis` 是构造参数、同步生效，这两层都去掉。
  JsEngineManager._(this._runtime);

  /// 创建底层 runtime 并完成通用配置
  ///
  /// 供本类以及直接使用 `getJavascriptRuntime` 的调用方复用，
  /// 保证各处的引擎能力一致（都支持 fetch）。
  ///
  /// `timeout` 是**兜底书源死循环**的关键参数：超时后 QuickJS 抛
  /// `InternalError: interrupted`，主 isolate 不再被永久阻塞
  ///（实测 1.5s 精确中断，且引擎可继续复用）。60 秒对正常书源足够宽裕
  ///（首次加载 1MB+ jsLib 通常也就几秒）。
  /// 批量书源校验期间收紧主 isolate 兜底超时，避免 worker 失败回落后
  /// 单条脚本冻结 UI 60 秒。普通阅读/发现仍用 60 秒。
  static int runtimeTimeoutMs = 60000;

  static JavascriptRuntime createRuntime() {
    return getJavascriptRuntime(
      timeout: runtimeTimeoutMs,
      // 放宽默认限制：包的默认栈 1MiB / 堆 64MiB 偏紧，
      // CryptoJS 之类的大库（AES/SHA 递归 + 大 Buffer）会触发 InternalError。
      stackSize: 4 * 1024 * 1024,
      memoryLimit: 0, // 0 = 不限制，与旧引擎行为对齐
      // standard 不含 fetch，需显式开启；
      // 不传 allowUrl 表示放开全部 URL（书源会请求任意站点）
      webApis: const JsWebApis.standard(fetch: JsFetchOptions()),
    );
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
    _bridge?.dispose();
    final bridge = JsBridge(_runtime, jsExt: jsExt);
    _bridge = bridge;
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
  Future<void> dispose() async => _close();

  /// 同步关闭底层引擎
  ///
  /// 关闭引擎本身没有任何异步步骤，抽成同步方法供 [dispose] 和 [withEngine]
  /// 共用：同步上下文可以直接调用，不必 `unawaited` 一个 Future。
  ///
  /// 这样也消除了原先「若将来 dispose 里加了必须执行完的异步清理该怎么办」
  /// 的隐患：新增的异步清理只能放进 [dispose]，而 [withEngine] 是同步 API，
  /// 编译器会强制它跟着升级为 Future，不会再有被静默跳过的清理。
  void disposeSync() => _close();

  void _close() {
    _bridge?.dispose();
    _bridge = null;
    try {
      _runtime.dispose();
    } catch (_) {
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
      // 用同步关闭路径：关闭动作本身没有异步步骤，不需要 unawaited，
      // 也不会出现「Future 里的清理被静默跳过」的情况（见 [_close]）。
      manager._close();
    }
  }
}
