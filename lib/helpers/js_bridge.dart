/// JS桥接层
///
/// 将JsExtensions方法注册到QuickJS引擎
///
/// 基于quickjs包的实际API实现
library;

import 'dart:async';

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
    _registerCommonMethods();

    // ==================== 网络请求（异步桥接） ====================

    _registerAsync('ajax', (args) => jsExt.ajax(_parseArgs(args)));
    _registerAsync('ajaxAsync', (args) => jsExt.ajaxAsync(_parseArgs(args)));
    _registerAsync(
      'webView',
      (args) => jsExt.webView(
        _getNullableString(args, 0),
        _getNullableString(args, 1),
        _getNullableString(args, 2),
      ),
    );
    _registerAsync(
      'webViewAsync',
      (args) => jsExt.webViewAsync(
        _getNullableString(args, 0),
        _getNullableString(args, 1),
        _getNullableString(args, 2),
      ),
    );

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
    _registerCommonMethods();

    // ==================== 网络请求（异步桥接） ====================

    _registerAsync('ajax', (args) => jsExt.ajax(_parseArgs(args)));
    _registerAsync('ajaxAsync', (args) => jsExt.ajaxAsync(_parseArgs(args)));
    _registerAsync(
      'webView',
      (args) => jsExt.webView(
        _getNullableString(args, 0),
        _getNullableString(args, 1),
        _getNullableString(args, 2),
      ),
    );
    _registerAsync(
      'webViewAsync',
      (args) => jsExt.webViewAsync(
        _getNullableString(args, 0),
        _getNullableString(args, 1),
        _getNullableString(args, 2),
      ),
    );

    // 注意：同步版本不注册console对象，因为需要await eval
    // 如果需要console，可以在Dart代码中手动注入
  }

  /// 注册通用方法（编码、JSON、字符串、工具等）
  void _registerCommonMethods() {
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
  }

  /// 注册单个同步方法（公开版本）
  void register(String name, dynamic Function(dynamic) callback) {
    _register(name, callback);
  }

  /// 注册单个异步方法（公开版本）
  void registerAsync(
    String name,
    Future<dynamic> Function(dynamic) callback,
  ) {
    _registerAsync(name, callback);
  }

  /// 注册同步桥接方法
  ///
  /// 适用于不需要异步操作的Dart方法（如编码、哈希等）
  /// JS端通过轮询全局变量获取返回值
  void _register(String name, dynamic Function(dynamic) callback) {
    try {
      if (_engine is JavascriptRuntime) {
        // 注册 Dart 回调，将结果存储在全局变量中
        _engine.onMessage(name, (dynamic args) {
          try {
            final result = callback(args);
            final resultStr = result?.toString() ?? '';

            // 将结果存储到 JS 全局变量中
            _engine.evaluate(
              '_bridgeResult_$name = ${_jsString(resultStr)};',
            );
          } catch (e) {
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

            // 轮询等待结果（最多等待 500ms）
            var startTime = Date.now();
            while (_bridgeResult_$name === undefined) {
              if (Date.now() - startTime > 500) {
                return null;
              }
            }

            return _bridgeResult_$name;
          };
        ''');
      } else {
        _engine.registerBridge(name, callback);
      }
    } catch (e) {
      print('[JsBridge] Failed to register $name: $e');
    }
  }

  /// 注册异步桥接方法
  ///
  /// 适用于需要异步操作的Dart方法（如网络请求、WebView等）
  /// JS端通过Promise获取返回值，需要使用await调用
  ///
  /// 使用方式：
  /// - JS中: `var result = await ajax(url);`
  /// - JS代码预处理会自动将 `java.ajax(url)` 转换为 `await ajax(url)`
  void _registerAsync(
    String name,
    Future<dynamic> Function(dynamic) callback,
  ) {
    try {
      if (_engine is JavascriptRuntime) {
        // 注册 Dart 异步回调
        _engine.onMessage(name, (dynamic args) {
          // 启动异步操作，完成后通过 evaluate 解析 Promise
          callback(args).then((result) {
            final resultStr = result?.toString() ?? '';
            try {
              _engine.evaluate(
                '_bridgeResolve_$name(${_jsString(resultStr)});',
              );
            } catch (e) {
              // evaluate 失败时尝试直接设置结果
              print('[JsBridge] Resolve evaluate failed for $name: $e');
              try {
                _engine.evaluate(
                  '_bridgeResult_$name = ${_jsString(resultStr)};',
                );
              } catch (_) {}
            }
          }).catchError((e) {
            try {
              _engine.evaluate(
                '_bridgeReject_$name(${_jsString('ERROR: $e')});',
              );
            } catch (err) {
              print('[JsBridge] Reject evaluate failed for $name: $err');
              try {
                _engine.evaluate(
                  '_bridgeResult_$name = "ERROR: $e";',
                );
              } catch (_) {}
            }
          });
        });

        // 在 JS 中创建返回 Promise 的异步函数
        _engine.evaluate('''
          var $name = function() {
            var args = Array.prototype.slice.call(arguments);
            return new Promise(function(resolve, reject) {
              _bridgeResolve_$name = resolve;
              _bridgeReject_$name = reject;
              sendMessage('$name', JSON.stringify(args));
            });
          };
        ''');
      } else {
        // 其他引擎降级为同步注册
        _engine.registerBridge(name, (args) {
          return callback(args);
        });
      }
    } catch (e) {
      print('[JsBridge] Failed to register async $name: $e');
    }
  }

  /// 将 Dart 值转换为 JS 字符串字面量
  String _jsString(dynamic value) {
    if (value == null) return 'null';
    if (value is bool) return value ? 'true' : 'false';
    if (value is num) return value.toString();
    // 字符串需要转义
    final str = value.toString();
    return "'${str.replaceAll('\\', '\\\\').replaceAll("'", "\\'").replaceAll('\n', '\\n').replaceAll('\r', '\\r')}'";
  }

  // ==================== 类型转换辅助 ====================

  String _getString(dynamic value) {
    // flutter_js 的 onMessage 回调传递的是 jsonDecode(message) 的结果
    // 当 JS 端调用 sendMessage(name, JSON.stringify(args)) 时，
    // 回调接收的是已解析的 Dart List，例如 ["Hello"]
    if (value is List && value.isNotEmpty) {
      return value[0]?.toString() ?? '';
    }
    if (value is String) {
      // 兼容非 flutter_js 引擎（可能传递原始 JSON 字符串）
      try {
        final decoded = _jsonDecode(value);
        if (decoded is List && decoded.isNotEmpty) {
          return decoded[0]?.toString() ?? '';
        }
        if (decoded is String) return decoded;
      } catch (_) {
        // 不是 JSON，直接返回
      }
      return value;
    }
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
    // flutter_js 的 onMessage 回调传递的是 jsonDecode(message) 的结果
    if (value is List && value.isNotEmpty) {
      return value[0]?.toString() ?? '';
    }
    if (value is String) {
      // 兼容非 flutter_js 引擎（可能传递原始 JSON 字符串）
      try {
        final decoded = _jsonDecode(value);
        if (decoded is List && decoded.isNotEmpty) {
          return decoded[0]?.toString() ?? '';
        }
        if (decoded is String) return decoded;
      } catch (_) {
        // 不是 JSON，直接返回
      }
      return value;
    }
    if (value is Map && value.containsKey('message')) {
      return value['message'].toString();
    }
    return value.toString();
  }

  /// 解析桥接参数，支持 JSON 字符串和直接值
  dynamic _parseArgs(dynamic args) {
    if (args is String) {
      // 尝试解析 JSON 数组
      try {
        final decoded = _jsonDecode(args);
        if (decoded is List && decoded.isNotEmpty) {
          // 单参数时直接返回第一个元素（兼容 java.ajax(url) 调用）
          return decoded.length == 1 ? decoded[0] : decoded;
        }
        return decoded;
      } catch (_) {
        return args;
      }
    }
    return args;
  }

  /// 从参数列表中获取可空字符串
  String? _getNullableString(dynamic args, int index) {
    dynamic parsed;
    if (args is String) {
      try {
        final decoded = _jsonDecode(args);
        if (decoded is List && index < decoded.length) {
          parsed = decoded[index];
        }
      } catch (_) {
        if (index == 0) parsed = args;
      }
    } else if (args is List && index < args.length) {
      parsed = args[index];
    }
    if (parsed == null) return null;
    final str = parsed.toString();
    return (str == 'null' || str.isEmpty) ? null : str;
  }

  /// 简单 JSON 解码（避免额外依赖）
  dynamic _jsonDecode(String str) {
    // 对于简单数组格式 ["arg1","arg2"]，手动解析
    if (str.startsWith('[') && str.endsWith(']')) {
      final inner = str.substring(1, str.length - 1).trim();
      if (inner.isEmpty) return [];
      final result = <dynamic>[];
      var current = StringBuffer();
      var inString = false;
      var escape = false;

      for (var i = 0; i < inner.length; i++) {
        final ch = inner[i];
        if (escape) {
          current.write(ch);
          escape = false;
          continue;
        }
        if (ch == '\\') {
          escape = true;
          continue;
        }
        if (ch == '"') {
          inString = !inString;
          continue;
        }
        if (ch == ',' && !inString) {
          result.add(_parseJsonValue(current.toString().trim()));
          current = StringBuffer();
          continue;
        }
        current.write(ch);
      }
      if (current.isNotEmpty) {
        result.add(_parseJsonValue(current.toString().trim()));
      }
      return result;
    }
    // 对于字符串值，去除引号
    if (str.startsWith('"') && str.endsWith('"')) {
      return str.substring(1, str.length - 1);
    }
    return str;
  }

  /// 解析 JSON 值
  dynamic _parseJsonValue(String value) {
    if (value.startsWith('"') && value.endsWith('"')) {
      return value.substring(1, value.length - 1);
    }
    if (value == 'null') return null;
    if (value == 'true') return true;
    if (value == 'false') return false;
    final numValue = num.tryParse(value);
    if (numValue != null) return numValue;
    return value;
  }
}
