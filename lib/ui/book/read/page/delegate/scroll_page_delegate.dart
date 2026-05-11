import 'package:flutter/material.dart';
import 'horizontal_page_delegate.dart';
import '../entities/page_direction.dart';

/// 滚动翻页代理 - 对应原 Android 项目的 ScrollPageDelegate.kt
class ScrollPageDelegate extends HorizontalPageDelegate {
  ScrollPageDelegate(super.readView);

  @override
  void onAnimStart(int animationSpeed) {
    final distanceX = _calculateDistanceX();
    startScroll(touchX, 0, distanceX, 0, animationSpeed);
  }

  double _calculateDistanceX() {
    switch (mDirection) {
      case PageDirection.next:
        if (isCancel) {
          var dis = viewWidth - startX + touchX;
          if (dis > viewWidth) {
            dis = viewWidth.toDouble();
          }
          return viewWidth - dis;
        } else {
          return -(touchX + (viewWidth - startX));
        }
      default: // PREV
        if (isCancel) {
          return -(touchX - startX);
        } else {
          return viewWidth - (touchX - startX);
        }
    }
  }

  @override
  void onDraw(Canvas canvas) {
    // 对应原项目 Line 70-72: onDraw 为空
    // 实际滚动在 curPage.scroll() 中处理
  }

  @override
  void setBitmap() {
    // 调用父类的截图方法
    super.setBitmap();
  }

  @override
  void onAnimStop() {
    if (!isCancel) {
      readView.fillPage(mDirection);
    }
  }

  @override
  void onScroll() {
    // 对应原项目 ScrollPageDelegate.onScroll Line 66-68
    // curPage.scroll((touchY - lastY).toInt())
    final scrollDistance = (touchY - lastY).toInt();
    curPage?.scroll(scrollDistance);
  }
}
