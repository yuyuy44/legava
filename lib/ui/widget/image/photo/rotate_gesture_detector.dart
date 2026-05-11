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

/// 旋转手势检测器
class RotateGestureDetector {
  static const int maxDegreesStep = 120;

  final OnRotateListener listener;

  RotateGestureDetector(this.listener);

  /// 处理手势事件
  void onTouchEvent(ScaleUpdateDetails details) {
    // TODO: Flutter 使用 ScaleGestureRecognizer 而非 MotionEvent
    // 需要重构为 Flutter 的手势系统

    // 原项目逻辑（Line 19-40）：
    // 1. ACTION_POINTER_DOWN/UP: 记录初始斜率
    // 2. ACTION_MOVE: 计算当前斜率，得出旋转角度
    // 3. 如果角度变化 <= 120度，触发回调
  }

  /// 计算斜率（对齐原项目 Line 43-49）
  double calculateSlope(Offset point1, Offset point2) {
    final dx = point2.dx - point1.dx;
    final dy = point2.dy - point1.dy;

    if (dx == 0) return double.infinity;
    return dy / dx;
  }

  /// 从斜率计算角度
  double slopeToDegrees(double slope) {
    return math.atan(slope) * 180 / math.pi;
  }
}
