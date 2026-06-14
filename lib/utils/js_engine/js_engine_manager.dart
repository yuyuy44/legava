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

import 'package:flutter_js/flutter_js.dart'; // JavascriptRuntime
import '../../helpers/js_bridge.dart';
import '../../helpers/js_extensions.dart';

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
  JsEngineManager._(this._runtime);

  /// 创建管理器实例
  ///
  /// 返回: JsEngineManager实例
  static Future<JsEngineManager> create() async {
    final runtime = getJavascriptRuntime(forceJavascriptCoreOnAndroid: false);
    return JsEngineManager._(runtime);
  }

  /// 同步创建管理器实例（用于同步上下文）
  ///
  /// 注意：仅在已知 JS 引擎已初始化的情况下使用
  /// 返回: JsEngineManager实例
  static JsEngineManager createSync() {
    final runtime = getJavascriptRuntime(forceJavascriptCoreOnAndroid: false);
    return JsEngineManager._(runtime);
  }

  /// 创建配置好的JS引擎
  ///
  /// [name] 引擎名称（用于标识）
  /// [source] 书源对象（可选，会注入到JsExtensions中）
  ///
  /// 返回: 配置好的JavascriptRuntime实例，已注册所有JsExtensions方法
  JavascriptRuntime createEngine(String name, {dynamic source}) {
    // 创建JsExtensions实例
    final jsExt = _JsExtensionsWrapper(source: source);

    // 创建桥接并注册所有方法
    final bridge = JsBridge(_runtime, jsExt: jsExt);
    bridge.registerAllSync();

    return _runtime;
  }

  /// 销毁管理器，释放所有资源
  Future<void> dispose() async {
    // JavascriptRuntime没有dispose方法，不需要清理
  }
}
