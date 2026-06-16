import 'package:flutter/material.dart';
import 'horizontal_page_delegate.dart';
import '../entities/page_direction.dart';

/// 封面翻页代理 - 对应原 Android 项目的 CoverPageDelegate.kt
class CoverPageDelegate extends HorizontalPageDelegate {
  // 阴影效果
  late Paint shadowPaint;

  CoverPageDelegate(super.readView) {
    _initShadow();
  }

  void _initShadow() {
    shadowPaint = Paint()
      ..shader = LinearGradient(
        colors: [const Color(0x66111111), const Color(0x00000000)],
      ).createShader(const Rect.fromLTWH(0, 0, 30, 800));
  }

  @override
  void onDraw(Canvas canvas) {
    // 对应原项目 CoverPageDelegate.onDraw Line 22-53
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
      if (offsetX <= viewWidth) {
        // 绘制上一页并添加平移（对应原项目 Line 35-38）
        canvas.translate(distanceX.toDouble(), 0);
        prevTextPage?.draw(this, canvas, 0);
        _addShadow(distanceX.toDouble(), canvas);
      } else {
        // 直接绘制上一页（对应原项目 Line 40）
        prevTextPage?.draw(this, canvas, 0);
      }
    } else if (mDirection == PageDirection.next) {
      final width = viewWidth.toDouble();
      final height = viewHeight.toDouble();

      // 裁剪并绘制下一页（对应原项目 Line 43-47）
      // 原项目 withClip(left, top, right, bottom) 参数为坐标，不是宽高
      canvas.clipRect(Rect.fromLTRB(width + offsetX, 0, width, height));
      nextTextPage?.draw(this, canvas, 0);

      canvas.restore();
      canvas.save();

      // 绘制当前页并添加平移（对应原项目 Line 48-50）
      canvas.translate(distanceX - width, 0);
      curTextPage?.draw(this, canvas, 0);

      _addShadow(distanceX, canvas);
    }

    canvas.restore();
  }

  void _addShadow(double left, Canvas canvas) {
    if (left == 0) return;

    final dx = left < 0 ? left + viewWidth : left;

    // 绘制阴影
    canvas.save();
    canvas.translate(dx, 0);

    final shadowPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [const Color(0x66111111), const Color(0x00000000)],
      ).createShader(Rect.fromLTWH(0, 0, 30, viewHeight.toDouble()));

    canvas.drawRect(
      Rect.fromLTWH(0, 0, 30, viewHeight.toDouble()),
      shadowPaint,
    );

    canvas.restore();
  }

  @override
  void onAnimStop() {
    if (!isCancel) {
      readView.fillPage(mDirection);
    }
  }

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
}
