import 'package:flutter/material.dart';
import 'horizontal_page_delegate.dart';
import '../entities/page_direction.dart';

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

    final offsetX = touchX - startX;

    if ((mDirection == PageDirection.next && offsetX > 0) ||
        (mDirection == PageDirection.prev && offsetX < 0)) {
      return;
    }

    // 截图未就绪时不绘制（Flutter 截图是异步的，原项目是同步的）
    if (mDirection == PageDirection.prev && prevPicture == null) {
      return;
    }
    if (mDirection == PageDirection.next &&
        (nextPicture == null || curPicture == null)) {
      return;
    }

    final distanceX = offsetX > 0 ? offsetX - viewWidth : offsetX + viewWidth;

    canvas.save();

    if (mDirection == PageDirection.prev) {
      // 绘制当前页（对应原项目 Line 43-45）
      canvas.translate(distanceX + viewWidth.toDouble(), 0);
      if (curPicture != null) {
        canvas.drawPicture(curPicture!);
      }

      // 绘制上一页（对应原项目 Line 46-48）
      canvas.translate(-viewWidth.toDouble(), 0);
      if (prevPicture != null) {
        canvas.drawPicture(prevPicture!);
      }
    } else if (mDirection == PageDirection.next) {
      // 绘制下一页（对应原项目 Line 50-52）
      canvas.translate(distanceX, 0);
      if (nextPicture != null) {
        canvas.drawPicture(nextPicture!);
      }

      // 绘制当前页（对应原项目 Line 53-55）
      canvas.translate(-viewWidth.toDouble(), 0);
      if (curPicture != null) {
        canvas.drawPicture(curPicture!);
      }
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
