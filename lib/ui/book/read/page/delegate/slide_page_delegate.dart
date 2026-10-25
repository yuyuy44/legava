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

    // 边界保护：相邻页不存在（首页往前 / 末页往后）时没有可画的页面，
    // 或者手指反向拖过了起点 —— 这两种情况原实现直接 return，
    // 屏幕上只剩背景色，用户看到的就是「翻到了空白页」。
    // 这里改成始终把当前页画在原地，任何手势状态下都不会出现空白帧。
    final adjacentExists = mDirection == PageDirection.prev
        ? prevTextPage != null
        : mDirection == PageDirection.next
        ? nextTextPage != null
        : false;
    final reversed =
        (mDirection == PageDirection.next && offsetX > 0) ||
        (mDirection == PageDirection.prev && offsetX < 0);
    if (mDirection == PageDirection.none || reversed || !adjacentExists) {
      drawFullPage(canvas, curTextPage);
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
      // fillPage 返回 false = 相邻页不存在（首页往前 / 末页往后）：
      // 动画已经停在「翻过去」的位置，那一页却不存在，画面会保持空白。
      // 这里立刻失效重绘并清掉方向，让静态层把当前页画回来。
      if (!readView.fillPage(mDirection)) {
        mDirection = PageDirection.none;
        readView.invalidate();
      }
    }
  }
}
