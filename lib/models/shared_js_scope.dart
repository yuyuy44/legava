/// 共享 JS 作用域 - 对应原 Android 项目的 SharedJsScope.kt
///
/// 负责：
/// - 缓存和管理共享的 JavaScript 作用域
/// - 支持 JS 库的加载和执行
/// - LRU 缓存管理（最多 16 个作用域）
library;

import 'dart:async';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import '../utils/json_extensions.dart';
import '../utils/log_utils.dart';
import '../helpers/http/http_helper.dart';
import '../utils/js_engine/js_engine_manager.dart';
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
  static const int maxCacheSize = 16;

  /// 初始化
  static Future<void> init() async {
    final tempDir = await getTemporaryDirectory();
    _cacheFolder = Directory('${tempDir.path}/shareJs');

    if (!_cacheFolder!.existsSync()) {
      _cacheFolder!.createSync(recursive: true);
    }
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
                    final http = HttpHelper();
                    final response = await http.get(value);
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
              final engine = scope.createEngine('SharedJsScope', source: null);
              engine.evaluate(js);
            }
          }
        }
      } else {
        // 直接执行 JS 代码
        final engine = scope.createEngine('SharedJsScope', source: null);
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
      final oldestKey = _accessOrder.removeAt(0);
      final oldestScope = _scopeMap.remove(oldestKey);
      unawaited(oldestScope?.dispose());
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
