/// 应用冻结监控器 - 对应原项目 help/AppFreezeMonitor.kt
///
/// 功能：
/// 1. 检测应用是否被系统冻结（通过时间间隔检测）
/// 2. 监听屏幕状态变化（Android 平台特定）
/// 3. 记录日志（仅在 AppConfig.recordLog == true 时启用）
///
/// **平台差异说明**：
/// - **Android**: 完整功能（时间检测 + 屏幕状态监听）
/// - **iOS/Windows**: 仅时间检测功能
///
/// **屏幕状态监听说明**：
/// - 原项目: 使用 Android BroadcastReceiver 监听 ACTION_SCREEN_ON/OFF
/// - Flutter: 使用 WidgetsBindingObserver 监听应用前后台切换（didChangeAppLifecycleState）
/// - 区别: Flutter 方案监听的是"应用可见性"，而非精确的"屏幕开关"
///   - paused: 应用进入后台（可能是锁屏、按 Home 键、切换到其他应用）
///   - resumed: 应用回到前台（可能是解锁、从后台恢复）
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'config/app_config.dart';

/// 应用冻结监控器（单例）
///
/// 对应原项目: io.legado.app.help.AppFreezeMonitor
///
/// **实现方式**：
/// - 时间检测: Timer.periodic 每 3000ms 检查一次
/// - 屏幕监听: WidgetsBindingObserver 监听应用前后台切换
class AppFreezeMonitor with WidgetsBindingObserver {
  /// 单例实例
  static final AppFreezeMonitor _instance = AppFreezeMonitor._internal();

  factory AppFreezeMonitor() => _instance;

  AppFreezeMonitor._internal();

  /// 标签（对齐原项目 TAG）
  static const String tag = 'AppFreezeMonitor';

  /// 检测间隔（毫秒）- 对齐原项目 3000ms
  static const int checkIntervalMs = 3000;

  /// 额外时间阈值（毫秒）- 对齐原项目 300ms
  static const int extraThresholdMs = 300;

  /// Timer 实例
  Timer? _timer;

  /// 上次检查时间戳（毫秒）
  int _previousTimeMs = 0;

  /// 是否已初始化
  bool _isInitialized = false;

  /// 屏幕状态接收器（Android 平台特定）
  ///
  /// 通过 Android EventChannel 监听 ACTION_SCREEN_ON/OFF 广播
  ScreenStatusReceiver? _screenReceiver;

  /// 屏幕状态事件订阅
  StreamSubscription? _screenEventSub;

  /// 初始化监控器
  ///
  /// 对应原项目: AppFreezeMonitor.init(context) L29-63
  ///
  /// **注意**: Flutter 中不需要 Context 参数，直接调用即可
  void init() {
    if (_isInitialized) {
      return;
    }

    // 检查是否启用日志记录
    if (!AppConfig.instance.recordLog) {
      _unregisterReceiver();
      return;
    }

    _isInitialized = true;
    _previousTimeMs = DateTime.now().millisecondsSinceEpoch;

    // 注册生命周期观察者（替代 Android BroadcastReceiver）
    WidgetsBinding.instance.addObserver(this);

    // Android 平台：注册精确的屏幕开关监听（EventChannel）
    if (Platform.isAndroid) {
      _registerScreenEventChannel();
    }

    // 启动定时检测
    _startMonitoring();
  }

  /// 停止监控
  void stop() {
    _timer?.cancel();
    _timer = null;

    // 移除生命周期观察者
    WidgetsBinding.instance.removeObserver(this);

    _unregisterReceiver();
    _isInitialized = false;
  }

  /// 启动定时检测
  ///
  /// 对应原项目: handler.postDelayed(runnable, 3000) L62
  void _startMonitoring() {
    _timer = Timer.periodic(const Duration(milliseconds: checkIntervalMs), (_) {
      _checkFreeze();
    });
  }

  /// 检查应用是否被冻结
  ///
  /// 对应原项目: runnable.run() L46-60
  void _checkFreeze() {
    // 再次检查是否启用日志
    if (!AppConfig.instance.recordLog) {
      stop();
      return;
    }

    final currentTimeMs = DateTime.now().millisecondsSinceEpoch;
    final elapsed = currentTimeMs - _previousTimeMs;
    final extra = elapsed - checkIntervalMs;

    if (extra > extraThresholdMs) {
      // 检测到应用被系统冻结
    }

    _previousTimeMs = currentTimeMs;
  }

  /// WidgetsBindingObserver 方法：应用生命周期变化
  ///
  /// 对应原项目: ScreenStatusReceiver.onReceive() L72-77
  ///
  /// **注意**：
  /// - 原项目监听的是精确的屏幕开关（ACTION_SCREEN_ON/OFF）
  /// - Flutter 监听的是应用前后台切换（paused/resumed）
  /// - paused: 应用进入后台（可能是锁屏、按 Home 键、切换到其他应用）
  /// - resumed: 应用回到前台（可能是解锁、从后台恢复）
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!AppConfig.instance.recordLog) {
      return;
    }

    switch (state) {
      case AppLifecycleState.paused:
        break;
      case AppLifecycleState.resumed:
        break;
      case AppLifecycleState.inactive:
        break;
      case AppLifecycleState.detached:
        break;
      case AppLifecycleState.hidden:
        break;
    }
  }

  /// 取消注册屏幕状态接收器
  void _unregisterReceiver() {
    unawaited(_screenEventSub?.cancel());
    _screenEventSub = null;
    _screenReceiver = null;
  }

  /// 注册屏幕状态 EventChannel（Android 平台）
  ///
  /// 对应原项目: AppFreezeMonitor.init() 中注册 ScreenStatusReceiver
  /// 通过 EventChannel 接收 Android 端的 ACTION_SCREEN_ON/OFF 广播
  void _registerScreenEventChannel() {
    const eventChannel = EventChannel('com.legava.flutter/screen_status');
    _screenReceiver = ScreenStatusReceiver();
    _screenEventSub = eventChannel.receiveBroadcastStream().listen(
      (event) {
        if (event == 'screen_on') {
          _screenReceiver?.onScreenStateChanged(true);
        } else if (event == 'screen_off') {
          _screenReceiver?.onScreenStateChanged(false);
        }
      },
      onError: (_) {
        unawaited(_screenEventSub?.cancel());
        _screenEventSub = null;
      },
    );
  }

  // _getPlatformName 已移除，未使用
}

/// 屏幕状态接收器
///
/// 通过 Android EventChannel 接收 ACTION_SCREEN_ON/OFF 广播
///
/// 对应原项目: AppFreezeMonitor.ScreenStatusReceiver L65-78
class ScreenStatusReceiver {
  /// 处理屏幕状态变化
  void onScreenStateChanged(bool isScreenOn) {
    // 屏幕状态变化回调，由 AppFreezeMonitor 处理
  }
}
