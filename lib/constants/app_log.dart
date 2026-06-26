/// 应用日志 - 对应原项目的 constant/AppLog.kt
///
/// 功能：
/// - 记录应用日志
/// - 保存最近的100条日志
/// - 支持Toast提示（使用toastification，全平台支持）
/// - Debug模式下输出到控制台
library;

import 'package:flutter/material.dart'; // Text, Alignment
import 'package:toastification/toastification.dart'; // Toast提示（全平台）
import '../helpers/config/app_config.dart'; // AppConfig配置

/// 日志条目
class LogEntry {
  final DateTime timestamp;
  final String message;
  final Object? error;

  LogEntry({required this.timestamp, required this.message, this.error});
}

/// 应用日志类
class AppLog {
  /// 单例实例
  static final AppLog _instance = AppLog._internal();

  factory AppLog() => _instance;

  AppLog._internal();

  /// 日志列表（最多保存100条）
  final List<LogEntry> _logs = [];

  /// 最大日志数量
  static const int maxLogs = 100;

  /// 获取所有日志（只读副本）
  List<LogEntry> get logs => List.unmodifiable(_logs);

  /// 记录日志
  ///
  /// 对应原项目: AppLog.put() L17-35
  ///
  /// [message] 日志消息
  /// [error] 错误对象（可选）
  /// [toast] 是否显示Toast提示
  void put(String? message, {Object? error, bool toast = false}) {
    if (message == null) return;

    // Toast提示（使用toastification，全平台支持）
    if (toast) {
      toastification.show(
        title: Text(message),
        type: ToastificationType.info,
        style: ToastificationStyle.fillColored,
        autoCloseDuration: const Duration(seconds: 2),
        alignment: Alignment.bottomCenter,
        showProgressBar: false,
        closeOnClick: true,
        pauseOnHover: false,
        dragToClose: true,
        applyBlurEffect: true,
      );
    }

    // 如果超过最大数量，移除最旧的日志
    // 对齐原项目 AppLog.kt L22, L43: if (mLogs.size > 100)
    if (_logs.length > maxLogs) {
      _logs.removeLast();
    }

    // 添加新日志到开头
    final entry = LogEntry(
      timestamp: DateTime.now(),
      message: message,
      error: error,
    );
    _logs.insert(0, entry);

    // 输出到控制台（对应原项目 LogUtils.d L26-29）
    if (error == null) {
      debugPrint('[AppLog] $message');
    } else {
      debugPrint('[AppLog] $message\n$error');
    }

    // Debug模式下输出更详细的堆栈信息（对应原项目 L31-34）
    if (const bool.fromEnvironment('dart.vm.product') == false) {
      // 非生产模式（即Debug模式）
      final stackTrace = StackTrace.current;
      debugPrint('[AppLog-Debug] $stackTrace');
    }
  }

  /// 记录日志（不保存到持久化存储）
  ///
  /// 对应原项目: AppLog.putNotSave() L38-51
  ///
  /// 与 [put] 的关键区别（对齐原项目）：
  /// - [put] 调用 `LogUtils.d` 持久化日志到磁盘（Flutter 用 print 模拟）
  /// - [putNotSave] **不**调用 `LogUtils.d`，仅保留内存列表和 DEBUG 输出
  ///
  /// [message] 日志消息
  /// [error] 错误对象（可选）
  /// [toast] 是否显示Toast提示
  void putNotSave(String? message, {Object? error, bool toast = false}) {
    if (message == null) return;

    // Toast提示（使用toastification，全平台支持）
    if (toast) {
      toastification.show(
        title: Text(message),
        type: ToastificationType.info,
        style: ToastificationStyle.fillColored,
        autoCloseDuration: const Duration(seconds: 2),
        alignment: Alignment.bottomCenter,
        showProgressBar: false,
        closeOnClick: true,
        pauseOnHover: false,
        dragToClose: true,
        applyBlurEffect: true,
      );
    }

    // 如果超过最大数量，移除最旧的日志
    // 对齐原项目 AppLog.kt L22, L43: if (mLogs.size > 100)
    if (_logs.length > maxLogs) {
      _logs.removeLast();
    }

    // 添加新日志到开头（内存列表保留，对应原项目 L46: mLogs.add）
    final entry = LogEntry(
      timestamp: DateTime.now(),
      message: message,
      error: error,
    );
    _logs.insert(0, entry);

    // 注意：此处不对齐原项目 L26-29 的 LogUtils.d 调用（即不持久化到磁盘），
    // 但在 Debug 模式下输出堆栈信息以便调试（对应原项目 L47-50: BuildConfig.DEBUG）
    if (const bool.fromEnvironment('dart.vm.product') == false) {
      final stackTrace = StackTrace.current;
      // DEBUG 模式下输出到控制台（仅用于开发调试，不视为持久化）
      debugPrint('[AppLog-NotSave] $message');
      debugPrint('[AppLog-Debug] $stackTrace');
    }
  }

  /// 清除所有日志
  void clear() {
    _logs.clear();
  }

  /// 记录调试日志（仅在启用日志记录时）
  ///
  /// 对应原项目: AppLog.putDebug() L58-62
  ///
  /// [message] 日志消息
  /// [error] 错误对象（可选）
  void putDebug(String? message, {Object? error}) {
    // 检查是否启用日志记录（对应原项目 L59）
    // 使用 try/catch 避免 AppConfig 未初始化时崩溃（如在测试环境中）
    try {
      if (AppConfig().recordLog) {
        put(message, error: error);
      }
    } catch (_) {
      // AppConfig 未初始化时静默跳过（对应测试环境或启动早期）
    }
  }
}
