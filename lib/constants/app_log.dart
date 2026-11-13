/// 应用日志 - 对应原项目的 constant/AppLog.kt
///
/// 功能：
/// - 记录应用日志
/// - 保存最近的100条日志
/// - 支持Toast提示（使用toastification，全平台支持）
/// - Debug模式下输出到控制台（对应原项目 BuildConfig.DEBUG 下的 `Log.e`）
library;

import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:material_ui/material_ui.dart'; // Text, Alignment
import 'package:toastification/toastification.dart'; // Toast提示（全平台）

import '../helpers/config/app_config.dart'; // AppConfig配置
import '../utils/log_utils.dart'; // LogUtils（文件日志持久化）
import 'event_bus.dart'; // EventBus（日志变更通知）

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
  /// 对应原项目: AppLog.put() L17-43
  ///
  /// 原项目行为：
  /// 1. 调用 `LogUtils.d` 持久化到磁盘文件（受 AppConfig.recordLog 开关控制）
  /// 2. 发送 `EventBus.APP_LOG_UPDATED` 通知日志弹窗实时刷新
  /// 3. 在 `BuildConfig.DEBUG` 模式下输出到控制台（仅 DEBUG 模式）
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

    // 持久化到磁盘并输出控制台（对应原项目 AppLog.put 调用 LogUtils.d）。
    // LogUtils 按会话建一个 appLog-*.txt、7 天自动清理；是否落盘、甚至
    // 是否创建文件都由 AppConfig.recordLog 决定（见 LogUtils._fileLogEnabled）。
    //
    // 注意：此处**不要**再额外 debugPrint —— LogUtils.d 内部已通过
    // developer.log 输出过一次，否则同一条日志会在控制台出现两遍
    // （[AppLog] 与 [Legado] 各一份）。
    LogUtils.d(error == null ? message : '$message\n$error');
    _notifyUpdated();
  }

  /// 记录日志（不保存到持久化存储）
  ///
  /// 对应原项目: AppLog.putNotSave() L38-51
  ///
  /// 与 [put] 的关键区别（对齐原项目）：
  /// - [put] 调用 `LogUtils.d` 持久化日志到磁盘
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

    // 对应原项目 BuildConfig.DEBUG 下的 Log.e 输出
    // 仅在 DEBUG 模式下输出到控制台，避免 release 模式下产生噪声
    if (kDebugMode) {
      if (error == null) {
        debugPrint('[AppLog-NotSave] $message');
      } else {
        debugPrint('[AppLog-NotSave] $message\n$error');
      }
    }
    _notifyUpdated();
  }

  /// 通知日志弹窗刷新（对应原项目 postEvent(EventBus.APP_LOG_UPDATED, true)）
  void _notifyUpdated() {
    try {
      postEvent(EventBus.appLogUpdated, true);
    } catch (_) {
      // 事件总线不可用时不阻塞日志记录（与上游 runCatching 一致）
    }
  }

  /// 清除所有日志
  void clear() {
    _logs.clear();
    _notifyUpdated();
  }

  /// 导出日志为文本（对应原项目 AppLog.exportText）
  ///
  /// 顺序与内存列表相反（最旧在前，符合阅读习惯），每条为
  /// `yyyy-MM-dd HH:mm:ss.SSS message`（**完整四位年份**，与列表里的
  /// `yy-MM-dd` 短格式不同，对齐上游 exportText 的 SimpleDateFormat），
  /// 堆栈以 4 空格缩进附在其后。
  static String exportText(List<LogEntry> entries) {
    final buffer = StringBuffer();
    for (final entry in entries.reversed) {
      final t = entry.timestamp;
      final stamp =
          '${t.year.toString().padLeft(4, '0')}-'
          '${t.month.toString().padLeft(2, '0')}-'
          '${t.day.toString().padLeft(2, '0')} '
          '${t.hour.toString().padLeft(2, '0')}:'
          '${t.minute.toString().padLeft(2, '0')}:'
          '${t.second.toString().padLeft(2, '0')}.'
          '${t.millisecond.toString().padLeft(3, '0')}';
      buffer.writeln('$stamp ${entry.message}');
      final error = entry.error;
      if (error != null) {
        final stack = error.toString().trimRight();
        for (final line in stack.split('\n')) {
          buffer.writeln('    $line');
        }
      }
    }
    return buffer.toString();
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
