/// JS桥接层
///
/// 将JsExtensions方法注册到QuickJS引擎
///
/// 基于quickjs包的实际API实现
library;

// debugPrint
import 'package:flutter_js/flutter_js.dart'; // JavascriptRuntime
import './js_extensions.dart';

/// JsExtensions 的包装类，用于实例化
///
/// 因为 JsExtensions 是 mixin，不能直接实例化
class _JsExtensionsWrapper with JsExtensions {
  // 空的包装类，只是为了能够实例化 JsExtensions mixin
}

/// JS桥接管理器
class JsBridge {
  final dynamic _engine; // 支持JavascriptRuntime或其他引擎
  final JsExtensions jsExt; // 公开访问

  JsBridge(this._engine, {JsExtensions? jsExt})
    : jsExt = jsExt ?? _JsExtensionsWrapper();

  /// 注册所有JsExtensions方法到JS环境（异步版本 - 用于JsEngine）
  Future<void> registerAll() async {
    // ==================== 编码工具 ====================
    // ==================== 编码工具 ====================

    // Base64
    _register('base64Encode', (args) => jsExt.base64Encode(_getString(args)));

    _register('base64Decode', (args) => jsExt.base64Decode(_getString(args)));

    // MD5/SHA
    _register('md5', (args) => jsExt.md5(_getString(args)));

    _register('sha256', (args) => jsExt.sha256(_getString(args)));

    _register('sha1', (args) => jsExt.sha1(_getString(args)));

    // URL
    _register('encodeURI', (args) => jsExt.encodeURI(_getString(args)));

    _register('decodeURI', (args) => jsExt.decodeURI(_getString(args)));

    // escape
    _register('escape', (args) => jsExt.escape(_getString(args)));

    // HTML
    _register('htmlEncode', (args) => jsExt.htmlEncode(_getString(args)));

    _register('htmlDecode', (args) => jsExt.htmlDecode(_getString(args)));

    // Unicode
    _register('unicodeEscape', (args) => jsExt.unicodeEscape(_getString(args)));

    _register(
      'unicodeUnescape',
      (args) => jsExt.unicodeUnescape(_getString(args)),
    );

    // ==================== JSON处理 ====================

    _register('JSONStringify', (args) => jsExt.jsonStringify(args));

    _register('JSONParse', (args) => jsExt.jsonParse(_getString(args)));

    // ==================== 字符串处理 ====================

    _register('isJson', (args) => jsExt.isJson(_getString(args)));

    _register('isJsonObject', (args) => jsExt.isJsonObject(_getString(args)));

    _register('isJsonArray', (args) => jsExt.isJsonArray(_getString(args)));

    // ==================== 工具方法 ====================

    _register('uuid', (args) => jsExt.uuid());

    _register('timestamp', (args) => jsExt.timestamp());

    _register('formatDate', (args) {
      if (args is Map) {
        final ts = _getInt(args['timestamp'] ?? args[0]);
        final format = args['format'] ?? args[1] ?? 'yyyy-MM-dd HH:mm:ss';
        return jsExt.formatDate(ts, format: format);
      }
      return jsExt.formatDate(_getInt(args));
    });

    _register('log', (args) {
      print('[JS] $_toString(args)');
      return null;
    });

    // ==================== console对象 ====================

    // 在JS中创建console对象（同步）
    _engine.evaluate('''
      if (typeof console === 'undefined') {
        var console = {
          log: function(msg) {
            sendMessage('ConsoleLog', String(msg));
          },
          error: function(msg) {
            sendMessage('ConsoleError', String(msg));
          }
        };
      }
    ''');

    _register('consoleLog', (args) {
      print('[JS Console] $_toString(args)');
      return null;
    });

    _register('consoleError', (args) {
      print('[JS Error] $_toString(args)');
      return null;
    });
  }

  /// 注册所有JsExtensions方法到JS环境（同步版本 - 用于NativeJsEngine）
  void registerAllSync() {
    // ==================== 编码工具 ====================

    // Base64
    _register('base64Encode', (args) => jsExt.base64Encode(_getString(args)));

    _register('base64Decode', (args) => jsExt.base64Decode(_getString(args)));

    // MD5/SHA
    _register('md5', (args) => jsExt.md5(_getString(args)));

    _register('sha256', (args) => jsExt.sha256(_getString(args)));

    _register('sha1', (args) => jsExt.sha1(_getString(args)));

    // URL
    _register('encodeURI', (args) => jsExt.encodeURI(_getString(args)));

    _register('decodeURI', (args) => jsExt.decodeURI(_getString(args)));

    // escape
    _register('escape', (args) => jsExt.escape(_getString(args)));

    // HTML
    _register('htmlEncode', (args) => jsExt.htmlEncode(_getString(args)));

    _register('htmlDecode', (args) => jsExt.htmlDecode(_getString(args)));

    // Unicode
    _register('unicodeEscape', (args) => jsExt.unicodeEscape(_getString(args)));

    _register(
      'unicodeUnescape',
      (args) => jsExt.unicodeUnescape(_getString(args)),
    );

    // ==================== JSON处理 ====================

    _register('JSONStringify', (args) => jsExt.jsonStringify(args));

    _register('JSONParse', (args) => jsExt.jsonParse(_getString(args)));

    // ==================== 字符串处理 ====================

    _register('isJson', (args) => jsExt.isJson(_getString(args)));

    _register('isJsonObject', (args) => jsExt.isJsonObject(_getString(args)));

    _register('isJsonArray', (args) => jsExt.isJsonArray(_getString(args)));

    // ==================== 工具方法 ====================

    _register('uuid', (args) => jsExt.uuid());

    _register('timestamp', (args) => jsExt.timestamp());

    _register('formatDate', (args) {
      if (args is Map) {
        final ts = _getInt(args['timestamp'] ?? args[0]);
        final format = args['format'] ?? args[1] ?? 'yyyy-MM-dd HH:mm:ss';
        return jsExt.formatDate(ts, format: format);
      }
      return jsExt.formatDate(_getInt(args));
    });

    _register('log', (args) {
      print('[JS] $_toString(args)');
      return null;
    });

    // 注意：同步版本不注册console对象，因为需要await eval
    // 如果需要console，可以在Dart代码中手动注入
  }

  /// 注册单个方法（公开版本）
  void register(String name, dynamic Function(dynamic) callback) {
    _register(name, callback);
  }

  /// 注册单个方法
  void _register(String name, dynamic Function(dynamic) callback) {
    try {
      // flutter_js使用onMessage注册桥接方法（异步通信）
      if (_engine is JavascriptRuntime) {
        // 注册 Dart 回调，将结果存储在全局变量中
        _engine.onMessage(name, (dynamic args) {
          try {
            final result = callback(args);
            final resultStr = result?.toString() ?? '';

            // 将结果存储到 JS 全局变量中
            _engine.evaluate('_bridgeResult_$name = ${_jsString(resultStr)};');

            print('[JsBridge] $name called, result stored: $resultStr');
          } catch (e) {
            print('[JsBridge] Error in $name: $e');
            _engine.evaluate('_bridgeResult_$name = "ERROR: $e";');
          }
        });

        // 在 JS 中创建同步包装函数（通过轮询全局变量获得返回值）
        _engine.evaluate('''
          var $name = function() {
            var args = Array.prototype.slice.call(arguments);
            
            // 清空之前的结果
            _bridgeResult_$name = undefined;
            
            // 调用 Dart 方法
            sendMessage('$name', JSON.stringify(args));
            
            // 轮询等待结果（最多等待 100ms）
            var startTime = Date.now();
            while (_bridgeResult_$name === undefined) {
              if (Date.now() - startTime > 100) {
                return null;  // 超时返回 null
              }
            }
            
            return _bridgeResult_$name;
          };
        ''');

        print('[JsBridge] Registered $name via onMessage (sync simulation)');
      } else {
        // 其他引擎可能使用registerBridge
        _engine.registerBridge(name, callback);
      }
    } catch (e) {
      print('[JsBridge] Failed to register $name: $e');
    }
  }

  /// 将 Dart 值转换为 JS 字符串
  String _jsString(dynamic value) {
    if (value == null) return 'null';
    if (value is bool) return value ? 'true' : 'false';
    if (value is num) return value.toString();
    // 字符串需要转义
    final str = value.toString();
    return "'${str.replaceAll("'", "\\'").replaceAll('\n', '\\n').replaceAll('\r', '\\r')}'";
  }

  // ==================== 类型转换辅助 ====================

  String _getString(dynamic value) {
    if (value is String) return value;
    if (value is Map && value.containsKey('message')) {
      return value['message'].toString();
    }
    return value.toString();
  }

  int _getInt(dynamic value) {
    if (value is int) return value;
    if (value is double) return value.toInt();
    if (value is String) return int.tryParse(value) ?? 0;
    if (value is Map) {
      if (value.containsKey('timestamp')) return _getInt(value['timestamp']);
      if (value.containsKey(0)) return _getInt(value[0]);
    }
    return 0;
  }

  String _toString(dynamic value) {
    if (value is String) return value;
    if (value is Map && value.containsKey('message')) {
      return value['message'].toString();
    }
    return value.toString();
  }
}
