import 'package:flutter/material.dart';
import 'horizontal_page_delegate.dart';
import 'package:legava/view_models/read/page/entities/page_direction.dart';

/// 滑动翻页代理 - 对应原 Android 项目的 SlidePageDelegate.kt
class SlidePageDelegate extends HorizontalPageDelegate {
  SlidePageDelegate(super.readView);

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
    // 对应原项目 SlidePageDelegate.onDraw Line 34-57
    if (!isRunning) return;
    drawPageBackground(canvas);

    final offsetX = touchX - startX;

    if ((mDirection == PageDirection.next && offsetX > 0) ||
        (mDirection == PageDirection.prev && offsetX < 0)) {
      return;
    }

    final distanceX = offsetX > 0 ? offsetX - viewWidth : offsetX + viewWidth;

    canvas.save();

    if (mDirection == PageDirection.prev) {
      // 绘制当前页（对应原项目 Line 43-45，含 header/footer）
      canvas.translate(distanceX + viewWidth.toDouble(), 0);
      drawFullPage(canvas, curTextPage);

      // 绘制上一页（对应原项目 Line 46-48，含 header/footer）
      canvas.translate(-viewWidth.toDouble(), 0);
      drawFullPage(canvas, prevTextPage);
    } else if (mDirection == PageDirection.next) {
      // 绘制下一页（对应原项目 Line 50-52，含 header/footer）
      canvas.translate(distanceX, 0);
      drawFullPage(canvas, nextTextPage);

      // 绘制当前页（对应原项目 Line 53-55，含 header/footer）
      canvas.translate(-viewWidth.toDouble(), 0);
      drawFullPage(canvas, curTextPage);
    }

    canvas.restore();
  }

  @override
  void onAnimStop() {
    if (!isCancel) {
      readView.fillPage(mDirection);
    }
  }
}
