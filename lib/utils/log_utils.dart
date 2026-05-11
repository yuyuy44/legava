import 'dart:developer' as developer;
import 'package:flutter/foundation.dart';

/// 日志工具类 - 对应原 Android 项目的 LogUtils.kt
class LogUtils {
  static const String _defaultTag = 'Legado';
  static bool _enabled = kDebugMode;

  /// 启用/禁用日志
  static void setEnabled(bool enabled) {
    _enabled = enabled;
  }

  ///  verbose 级别日志
  static void v(String message, {String tag = _defaultTag}) {
    if (!_enabled) return;
    developer.log(message, name: tag, level: 500);
  }

  ///  debug 级别日志
  static void d(String message, {String tag = _defaultTag}) {
    if (!_enabled) return;
    developer.log(message, name: tag, level: 700);
  }

  ///  info 级别日志
  static void i(String message, {String tag = _defaultTag}) {
    if (!_enabled) return;
    developer.log(message, name: tag, level: 800);
  }

  ///  warning 级别日志
  static void w(String message, {String tag = _defaultTag, Object? error}) {
    if (!_enabled) return;
    developer.log(message, name: tag, level: 900, error: error);
  }

  ///  error 级别日志
  static void e(String message, {String tag = _defaultTag, Object? error, StackTrace? stackTrace}) {
    if (!_enabled) return;
    developer.log(message, name: tag, level: 1000, error: error, stackTrace: stackTrace);
  }

  /// 打印 JSON 数据（格式化）
  static void printJson(String json, {String tag = _defaultTag}) {
    if (!_enabled) return;
    
    try {
      // 简单的 JSON 格式化
      var formatted = json.replaceAllMapped(
        RegExp(r'([,:{}])\s*'),
        (match) => '${match.group(1)}\n',
      );
      d(formatted, tag: tag);
    } catch (e) {
      d(json, tag: tag);
    }
  }

  /// 打印列表
  static void printList<T>(List<T> list, {String tag = _defaultTag, String title = 'List'}) {
    if (!_enabled) return;
    
    d('$title (${list.length} items):');
    for (int i = 0; i < list.length; i++) {
      d('  [$i] ${list[i]}', tag: tag);
    }
  }

  /// 打印 Map
  static void printMap<K, V>(Map<K, V> map, {String tag = _defaultTag, String title = 'Map'}) {
    if (!_enabled) return;
    
    d('$title (${map.length} entries):');
    map.forEach((key, value) {
      d('  $key: $value', tag: tag);
    });
  }

  /// 性能计时
  static Future<T> timed<T>(String label, Future<T> Function() operation) async {
    final startTime = DateTime.now();
    d('⏱️ Start: $label');
    
    try {
      final result = await operation();
      final endTime = DateTime.now();
      final duration = endTime.difference(startTime);
      d('✅ Complete: $label (${duration.inMilliseconds}ms)');
      return result;
    } catch (error, stackTrace) {
      final endTime = DateTime.now();
      final duration = endTime.difference(startTime);
      e('❌ Failed: $label (${duration.inMilliseconds}ms)', error: error, stackTrace: stackTrace);
      rethrow;
    }
  }

  /// 条件日志
  static void logIf(bool condition, String message, {String tag = _defaultTag}) {
    if (condition && _enabled) {
      d(message, tag: tag);
    }
  }

  /// 只在调试模式打印
  static void debugPrint(String message) {
    if (kDebugMode) {
      print(message);
    }
  }
}
