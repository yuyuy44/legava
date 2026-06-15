import 'dart:ui' as ui;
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
      if (offsetX <= viewWidth) {
        // 绘制上一页并添加平移（对应原项目 Line 35-38）
        canvas.translate(distanceX.toDouble(), 0);
        _drawRecorder(canvas, prevRecorder);
        _addShadow(distanceX.toDouble(), canvas);
      } else {
        // 直接绘制上一页（对应原项目 Line 40）
        _drawRecorder(canvas, prevRecorder);
      }
    } else if (mDirection == PageDirection.next) {
      final width = viewWidth.toDouble();
      final height = viewHeight.toDouble();

      // 裁剪并绘制下一页（对应原项目 Line 43-47）
      // 原项目 withClip(left, top, right, bottom) 参数为坐标，不是宽高
      canvas.clipRect(Rect.fromLTRB(width + offsetX, 0, width, height));
      _drawRecorder(canvas, nextRecorder);

      canvas.restore();
      canvas.save();

      // 绘制当前页并添加平移（对应原项目 Line 48-50）
      canvas.translate(distanceX - width, 0);
      _drawRecorder(canvas, curRecorder);

      _addShadow(distanceX, canvas);
    }

    canvas.restore();
  }

  /// 绘制 Recorder 到 Canvas（对应原项目 recorder.draw(canvas)）
  void _drawRecorder(Canvas canvas, ui.PictureRecorder recorder) {
    try {
      // 根据 recorder 选择对应的 Picture
      ui.Picture? picture;

      if (identical(recorder, prevRecorder)) {
        picture = prevPicture;
      } else if (identical(recorder, curRecorder)) {
        picture = curPicture;
      } else if (identical(recorder, nextRecorder)) {
        picture = nextPicture;
      }

      // 如果 Picture 存在，绘制它
      if (picture != null) {
        canvas.drawPicture(picture);
      }
    } catch (e) {
      // 如果录制器为空或已使用，跳过绘制
      debugPrint('CoverPageDelegate._drawRecorder error: $e');
    }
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
  void setBitmap() {
    // 对应原项目 CoverPageDelegate.setBitmap Line 55-67
    // CoverPageDelegate 有自己的截图逻辑，不同于父类
    // 但仍需要 upRecorder() 和 endRecording() 流程来管理 Picture
    switch (mDirection) {
      case PageDirection.prev:
        // 上一页：只截取 prevPage
        asyncSetBitmap();
        break;
      case PageDirection.next:
        // 下一页：截取 nextPage 和 curPage
        asyncSetBitmap();
        break;
      default:
        break;
    }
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
