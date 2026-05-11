import 'dart:async';
import 'package:flutter/foundation.dart';

/// 滚动计时器 - 对应原 Android 项目的 ScrollTimer.kt
///
/// 原项目使用 Timer 实现定时自动滚动
/// Flutter 可以使用 Timer.periodic 或 AnimationController 实现
class ScrollTimer {
  Timer? _timer;
  final Duration interval;
  final VoidCallback onTick;

  ScrollTimer({
    this.interval = const Duration(milliseconds: 100),
    required this.onTick,
  });

  /// 开始自动滚动
  void start() {
    stop(); // 先停止之前的定时器
    _timer = Timer.periodic(interval, (_) {
      onTick();
    });
  }

  /// 停止自动滚动
  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  /// 是否正在运行
  bool get isRunning => _timer?.isActive ?? false;

  /// 释放资源
  void dispose() {
    stop();
  }
}
