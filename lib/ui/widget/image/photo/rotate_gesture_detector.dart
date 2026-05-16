/// 旋转手势检测器 - 对应原项目的 RotateGestureDetector.kt (54行)
///
/// 功能：检测双指旋转手势
library;

import 'dart:math' as math;

import 'package:flutter/gestures.dart';

/// 旋转监听器接口
abstract class OnRotateListener {
  /// 旋转回调
  void onRotate(double degrees, double focusX, double focusY);
}

/// 旋转手势识别器（对齐原项目 RotateGestureDetector）
class RotateGestureRecognizer extends OneSequenceGestureRecognizer {
  final OnRotateListener listener;

  static const int maxDegreesStep = 120;

  double _prevSlope = 0.0;
  double _currSlope = 0.0;

  Offset? _pointer1Position;
  Offset? _pointer2Position;
  int? _pointer1Id;
  int? _pointer2Id;

  RotateGestureRecognizer({required this.listener, super.debugOwner});

  @override
  String get debugDescription => 'rotate';

  @override
  void addPointer(PointerEvent event) {
    startTrackingPointer(event.pointer);
    if (event is PointerDownEvent) {
      if (_pointer1Id == null) {
        _pointer1Id = event.pointer;
        _pointer1Position = event.position;
      } else if (_pointer2Id == null) {
        _pointer2Id = event.pointer;
        _pointer2Position = event.position;
        // 两个手指都按下，记录初始斜率（对应原项目 Line 24）
        _prevSlope = _calculateSlope(_pointer1Position!, _pointer2Position!);
      }
    }
    resolve(GestureDisposition.accepted);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerMoveEvent &&
        _pointer1Position != null &&
        _pointer2Position != null) {
      // 更新手指位置
      if (event.pointer == _pointer1Id) {
        _pointer1Position = event.position;
      } else if (event.pointer == _pointer2Id) {
        _pointer2Position = event.position;
      }

      // 计算当前斜率（对应原项目 Line 27）
      _currSlope = _calculateSlope(_pointer1Position!, _pointer2Position!);

      // 计算角度（对应原项目 Line 29-30）
      final currDegrees = _slopeToDegrees(_currSlope);
      final prevDegrees = _slopeToDegrees(_prevSlope);

      // 计算角度差（对应原项目 Line 32）
      final deltaSlope = currDegrees - prevDegrees;

      // 如果角度变化在合理范围内，触发回调（对应原项目 Line 34-36）
      if (deltaSlope.abs() <= maxDegreesStep) {
        // 计算焦点位置（对应原项目 Line 35）
        final focusX = (_pointer1Position!.dx + _pointer2Position!.dx) / 2;
        final focusY = (_pointer1Position!.dy + _pointer2Position!.dy) / 2;

        listener.onRotate(deltaSlope, focusX, focusY);
      }

      // 更新前一次斜率（对应原项目 Line 37）
      _prevSlope = _currSlope;
    } else if (event is PointerUpEvent || event is PointerCancelEvent) {
      // 手指抬起，重置状态（对应原项目 Line 23）
      if (event.pointer == _pointer1Id) {
        _pointer1Id = null;
        _pointer1Position = null;
      } else if (event.pointer == _pointer2Id) {
        _pointer2Id = null;
        _pointer2Position = null;
      }

      // 如果只剩一个手指或没有手指，重置斜率
      if (_pointer1Position == null || _pointer2Position == null) {
        _prevSlope = 0.0;
        _currSlope = 0.0;
      }
    }
  }

  @override
  void acceptGesture(int pointer) {}

  @override
  void rejectGesture(int pointer) {
    stopTrackingPointer(pointer);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {}

  /// 计算斜率（对齐原项目 Line 43-49）
  double _calculateSlope(Offset point1, Offset point2) {
    final dx = point2.dx - point1.dx;
    final dy = point2.dy - point1.dy;

    if (dx == 0) return double.infinity;
    return dy / dx;
  }

  /// 从斜率计算角度
  double _slopeToDegrees(double slope) {
    if (slope.isInfinite) return 90.0;
    return math.atan(slope) * 180 / math.pi;
  }
}
