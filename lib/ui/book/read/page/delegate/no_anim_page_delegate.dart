import 'package:flutter/material.dart';
import 'horizontal_page_delegate.dart';

/// 无动画翻页代理 - 对应原 Android 项目的 NoAnimPageDelegate.kt
class NoAnimPageDelegate extends HorizontalPageDelegate {
  NoAnimPageDelegate(super.readView);

  @override
  void onAnimStart(int animationSpeed) {
    if (!isCancel) {
      readView.fillPage(mDirection);
    }
    stopScroll();
  }

  @override
  void setBitmap() {
    // 无需截图
  }

  @override
  void onDraw(Canvas canvas) {
    // 无需绘制
  }

  @override
  void onAnimStop() {
    // 无需处理
  }
}
