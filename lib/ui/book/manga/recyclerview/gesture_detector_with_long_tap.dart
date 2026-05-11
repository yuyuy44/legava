import 'dart:async';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// 手势检测器监听器 - 对应原 Android 项目的 GestureDetectorWithLongTap.Listener
abstract class GestureListener {
  /// 单击
  void onTap() {}

  /// 双击
  void onDoubleTap() {}

  /// 长按确认（延迟后触发）
  void onLongTapConfirmed(Offset position) {}

  /// 按下
  void onDown(Offset position) {}

  /// 移动
  void onMove(Offset position) {}

  /// 抬起
  void onUp(Offset position) {}
}

/// 手势检测器（支持长按）- 对应原 Android 项目的 GestureDetectorWithLongTap.kt
///
/// 实现功能：
/// - 单击、双击检测
/// - 长按确认（延迟触发）
/// - 移动距离检测（超过阈值取消长按）
class GestureDetectorWithLongTap {
  final GestureListener listener;
  final double slop; // 移动阈值
  final Duration longTapTime; // 长按时间
  final Duration doubleTapTime; // 双击时间窗口

  Timer? _longTapTimer;
  Timer? _doubleTapTimer;
  Offset _downPosition = Offset.zero;
  DateTime? _lastUpTime;
  bool _isTracking = false;
  int _tapCount = 0;

  GestureDetectorWithLongTap({
    required this.listener,
    this.slop = 18.0, // 默认触摸斜率
    this.longTapTime = const Duration(milliseconds: 500), // 默认长按时间
    this.doubleTapTime = const Duration(milliseconds: 300), // 默认双击窗口
  });

  /// 处理手势事件
  void handleEvent(PointerEvent event) {
    if (event is PointerDownEvent) {
      _handleDown(event.position);
    } else if (event is PointerMoveEvent) {
      _handleMove(event.position);
    } else if (event is PointerUpEvent) {
      _handleUp(event.position);
    } else if (event is PointerCancelEvent) {
      _handleCancel();
    }
  }

  /// 处理按下事件
  void _handleDown(Offset position) {
    listener.onDown(position);
    _downPosition = position;
    _isTracking = true;

    // 检查是否是双击后的第二次点击
    final now = DateTime.now();
    if (_lastUpTime != null && now.difference(_lastUpTime!) > doubleTapTime) {
      // 启动长按定时器
      _longTapTimer?.cancel();
      _longTapTimer = Timer(longTapTime, () {
        listener.onLongTapConfirmed(_downPosition);
      });
    }
  }

  /// 处理移动事件
  void _handleMove(Offset position) {
    listener.onMove(position);

    // 如果移动距离超过阈值，取消长按
    if (_isTracking) {
      final dx = position.dx - _downPosition.dx;
      final dy = position.dy - _downPosition.dy;
      if (dx.abs() > slop || dy.abs() > slop) {
        _longTapTimer?.cancel();
        _isTracking = false;
      }
    }
  }

  /// 处理抬起事件
  void _handleUp(Offset position) {
    listener.onUp(position);
    _lastUpTime = DateTime.now();
    _longTapTimer?.cancel();
    _isTracking = false;

    // 检测单击和双击
    _tapCount++;

    if (_tapCount == 1) {
      // 第一次点击，启动双击定时器
      _doubleTapTimer?.cancel();
      _doubleTapTimer = Timer(doubleTapTime, () {
        // 超时后认为是单击
        listener.onTap();
        _tapCount = 0;
      });
    } else if (_tapCount == 2) {
      // 第二次点击，取消单击定时器，触发双击
      _doubleTapTimer?.cancel();
      listener.onDoubleTap();
      _tapCount = 0;
    }
  }

  /// 处理取消事件
  void _handleCancel() {
    _longTapTimer?.cancel();
    _isTracking = false;
  }

  /// 释放资源
  void dispose() {
    _longTapTimer?.cancel();
    _doubleTapTimer?.cancel();
    _longTapTimer = null;
    _doubleTapTimer = null;
  }
}
