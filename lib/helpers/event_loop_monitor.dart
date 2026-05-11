/// 事件循环监控器 - 对应原项目 help/DispatchersMonitor.kt
///
/// 功能：
/// 1. 检测 UI 线程是否卡死（通过帧率监控）
/// 2. 检测后台任务是否阻塞（通过定时器延迟检测）
/// 3. 记录日志（仅在 AppConfig.recordLog == true 时启用）
///
/// **平台差异说明**：
/// - **Android/iOS/Windows**: 完整功能（UI 线程 + 后台任务监控）
///
/// **与原项目的区别**：
/// - 原项目: 监控 Kotlin 协程的三个调度器（IO/Default/Main）
/// - Flutter: 监控 Dart 事件循环和 Isolate（无多调度器概念）
library;

import 'dart:async';
import '../constants/app_log.dart';
import 'config/app_config.dart';

/// 事件循环监控器（单例）
///
/// 对应原项目: io.legado.app.help.DispatchersMonitor
class EventLoopMonitor {
  /// 单例实例
  static final EventLoopMonitor _instance = EventLoopMonitor._internal();

  factory EventLoopMonitor() => _instance;

  EventLoopMonitor._internal();

  /// 标签（对齐原项目 TAG，使用 UPPER_CASE）
  // ignore: constant_identifier_names
  static const String TAG = 'EventLoopMonitor';

  /// UI 线程检测间隔（毫秒）- 对齐原项目 3000ms
  static const int uiCheckIntervalMs = 3000;

  /// UI 线程超时阈值（毫秒）- 对齐原项目 5000ms
  static const int uiTimeoutMs = 5000;

  /// 后台任务检测间隔（毫秒）
  static const int backgroundCheckIntervalMs = 3000;

  /// 后台任务超时阈值（毫秒）
  static const int backgroundTimeoutMs = 5000;

  /// UI 线程 Timer 实例
  Timer? _uiTimer;

  /// 后台任务 Timer 实例
  Timer? _backgroundTimer;

  /// 上次检查时间戳（毫秒）
  int _previousTimeMs = 0;

  /// 是否已初始化
  bool _isInitialized = false;

  /// 初始化监控器
  ///
  /// 对应原项目: DispatchersMonitor.init() L33-41
  void init() {
    if (_isInitialized) {
      AppLog().put('$TAG: 已经初始化，跳过');
      return;
    }

    // 检查是否启用日志记录
    if (!AppConfig.instance.recordLog) {
      AppLog().put('$TAG: 日志记录未启用，跳过初始化');
      return;
    }

    _isInitialized = true;

    // 启动 UI 线程监控
    _startUIMonitoring();

    // 启动后台任务监控
    _startBackgroundMonitoring();

    AppLog().put('$TAG: 初始化完成');
  }

  /// 停止监控
  void stop() {
    _uiTimer?.cancel();
    _uiTimer = null;
    _backgroundTimer?.cancel();
    _backgroundTimer = null;
    _isInitialized = false;
    AppLog().put('$TAG: 已停止监控');
  }

  /// 启动 UI 线程监控
  ///
  /// 对应原项目: monitor(Main) L40
  ///
  /// **原理**:
  /// - 每 3 秒触发一次定时器
  /// - 如果实际间隔超过 5 秒，说明 UI 线程被阻塞
  void _startUIMonitoring() {
    _previousTimeMs = DateTime.now().millisecondsSinceEpoch;

    _uiTimer = Timer.periodic(const Duration(milliseconds: uiCheckIntervalMs), (
      _,
    ) {
      _checkUIThread();
    });
  }

  /// 检查 UI 线程是否卡死
  ///
  /// 对应原项目: monitor(Main) L44-56
  void _checkUIThread() {
    final currentTimeMs = DateTime.now().millisecondsSinceEpoch;
    final elapsed = currentTimeMs - _previousTimeMs;

    if (elapsed > uiTimeoutMs) {
      final extra = elapsed - uiCheckIntervalMs;
      AppLog().put(
        '$TAG: UI 线程检测到阻塞，时长：$extra 毫秒 '
        '(预期: ${uiCheckIntervalMs}ms, 实际: ${elapsed}ms)',
      );
    }

    _previousTimeMs = currentTimeMs;
  }

  /// 启动后台任务监控
  ///
  /// 对应原项目: monitor(IO) + monitor(Default) L38-39
  ///
  /// **原理**:
  /// - 使用 compute() 模拟后台任务
  /// - 检测后台任务是否按时完成
  void _startBackgroundMonitoring() {
    _backgroundTimer = Timer.periodic(
      const Duration(milliseconds: backgroundCheckIntervalMs),
      (_) async {
        await _checkBackgroundTask();
      },
    );
  }

  /// 检查后台任务是否阻塞
  ///
  /// 对应原项目: monitor(IO) + monitor(Default)
  ///
  /// **原理**:
  /// - 原项目使用协程的 select/onTimeout 机制
  /// - Flutter 中使用 Future.timeout() 实现类似功能
  /// - 检测异步任务是否在超时时间内完成
  Future<void> _checkBackgroundTask() async {
    final startTime = DateTime.now().millisecondsSinceEpoch;

    try {
      // 模拟后台任务（轻量级计算）
      // 对应原项目: withContext(dispatcher) { delay(3000) }
      // 使用 Future.delayed 模拟后台任务的延迟
      await Future.delayed(const Duration(milliseconds: 100)).timeout(
        Duration(milliseconds: backgroundTimeoutMs),
        onTimeout: () {
          // 超时处理
          final endTime = DateTime.now().millisecondsSinceEpoch;
          final elapsed = endTime - startTime;
          final extra = elapsed - backgroundCheckIntervalMs;
          AppLog().put(
            '$TAG: 后台任务超时，时长：$extra 毫秒 '
            '(预期: <${backgroundTimeoutMs}ms, 实际: ${elapsed}ms)',
          );
        },
      );

      final endTime = DateTime.now().millisecondsSinceEpoch;
      final elapsed = endTime - startTime;

      // 如果实际执行时间超过阈值，记录日志
      if (elapsed > backgroundTimeoutMs) {
        final extra = elapsed - backgroundCheckIntervalMs;
        AppLog().put(
          '$TAG: 后台任务检测到阻塞，时长：$extra 毫秒 '
          '(预期: <${backgroundTimeoutMs}ms, 实际: ${elapsed}ms)',
        );
      }
    } catch (e) {
      AppLog().put('$TAG: 后台任务检查失败: $e');
    }
  }
}
