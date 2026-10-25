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

    // 位移限制在一屏之内：来回拖动时手指可能拖出 ±一屏，
    // 那样两页会被画到几乎相同的位置 —— 就是「上下文本穿透重叠」。
    final width = viewWidth.toDouble();
    final offsetX = (touchX - startX).clamp(-width, width);

    // 方向为 none（本次手势没判定出方向），或手指反向拖过起点：
    // 与上游一致，只保留背景色，不再画任何页面。
    //
    // ⚠️ 这里**不能**补画当前页：动画层下面是静态的页面 Widget 层，
    // 两层画同一页会因为微小偏移出现「上下文本穿透重叠」。
    // 松手时的空白页由 onAnimStop 里的 fillPage 失败兜底（invalidate）解决。
    if (mDirection == PageDirection.none ||
        (mDirection == PageDirection.next && offsetX > 0) ||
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
