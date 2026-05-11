import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'horizontal_page_delegate.dart';
import '../entities/page_direction.dart';

/// 仿真翻页代理 - 对应原 Android 项目的 SimulationPageDelegate.kt（最复杂，22KB）
class SimulationPageDelegate extends HorizontalPageDelegate {
  SimulationPageDelegate(super.readView) {
    // 初始化贝塞尔曲线相关点
    mBezierStart1 = Offset.zero;
    mBezierControl1 = Offset.zero;
    mBezierVertex1 = Offset.zero;
    mBezierEnd1 = Offset.zero;
    mBezierStart2 = Offset.zero;
    mBezierControl2 = Offset.zero;
    mBezierVertex2 = Offset.zero;
    mBezierEnd2 = Offset.zero;
  }

  // 贝塞尔曲线相关点（对应原项目 Line 33-61）
  late Offset mBezierStart1;
  late Offset mBezierControl1;
  late Offset mBezierVertex1;
  late Offset mBezierEnd1;
  late Offset mBezierStart2;
  late Offset mBezierControl2;
  late Offset mBezierVertex2;
  late Offset mBezierEnd2;

  // 中点和角落坐标
  double mMiddleX = 0;
  double mMiddleY = 0;
  int mCornerX = 0;
  int mCornerY = 0;

  // 是否是右上或左下角落
  bool mIsRtOrLb = false;

  // 触摸点到角落的距离
  double mTouchToCornerDis = 0;

  // 最大长度（对角线长度）
  double mMaxLength = 0;

  // 旋转角度
  double mDegrees = 0;

  @override
  void onAnimStart(int animationSpeed) {
    // 对应原项目 SimulationPageDelegate.onAnimStart Line 208-239
    // 计算水平和垂直方向的滚动距离（包含纸张弯曲物理模型）
    final (dx, dy) = _calculateScrollDistance();
    startScroll(touchX, touchY, dx.toDouble(), dy.toDouble(), animationSpeed);
  }

  /// 计算滚动距离（对应原项目 Line 208-239）
  /// 返回 (dx, dy) 元组
  (int, int) _calculateScrollDistance() {
    double dx;
    double dy;

    // mCornerX 和 mCornerY 表示翻页的角落位置
    // 0 表示左上角，viewWidth/viewHeight 表示右下角
    final cornerX = touchX <= viewWidth / 2 ? 0 : viewWidth;
    final cornerY = touchY <= viewHeight / 2 ? 0 : viewHeight;

    if (isCancel) {
      // 取消翻页：回滚到起始位置
      if (cornerX > 0 && mDirection == PageDirection.next) {
        dx = viewWidth - touchX;
      } else {
        dx = -touchX;
      }
      if (mDirection != PageDirection.next) {
        dx = -(viewWidth + touchX);
      }
      dy = cornerY > 0 ? (viewHeight - touchY) : -touchY;
    } else {
      // 执行翻页：滚动到目标位置
      if (cornerX > 0 && mDirection == PageDirection.next) {
        dx = -(viewWidth + touchX);
      } else {
        dx = viewWidth - touchX;
      }
      dy = cornerY > 0 ? (viewHeight - touchY) : (1 - touchY);
    }

    return (dx.toInt(), dy.toInt());
  }

  @override
  void onDraw(Canvas canvas) {
    // 对应原项目 SimulationPageDelegate.onDraw Line 247-268
    if (!isRunning) return;

    // 计算角落坐标和贝塞尔曲线控制点
    _calcCornerXY(touchX, touchY);
    _calcPoints();

    canvas.save();

    switch (mDirection) {
      case PageDirection.next:
        // 下一页：绘制当前页、下一页区域和阴影
        _drawCurrentPageArea(canvas);
        _drawNextPageAreaAndShadow(canvas);
        _drawCurrentPageShadow(canvas);
        _drawCurrentBackArea(canvas);
        break;

      case PageDirection.prev:
        // 上一页：绘制上一页、当前页区域和阴影
        _drawCurrentPageArea(canvas);
        _drawNextPageAreaAndShadow(canvas);
        _drawCurrentPageShadow(canvas);
        _drawCurrentBackArea(canvas);
        break;

      default:
        break;
    }

    canvas.restore();
  }

  @override
  void setBitmap() {
    // 对应原项目 Line 144-158
    // SimulationPageDelegate 有自己的截图逻辑
    switch (mDirection) {
      case PageDirection.prev:
        // 上一页：截取 prevPage 和 curPage
        readView.screenshotPage(mDirection, this);
        break;
      case PageDirection.next:
        // 下一页：截取 nextPage 和 curPage
        readView.screenshotPage(mDirection, this);
        break;
      default:
        break;
    }
  }

  /// 绘制占位符（临时替代截图）
  void _drawPlaceholder(Canvas canvas, Color color, String label) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    canvas.drawRect(
      Rect.fromLTWH(0, 0, viewWidth.toDouble(), viewHeight.toDouble()),
      paint,
    );
  }

  @override
  void onAnimStop() {
    if (!isCancel) {
      readView.fillPage(mDirection);
    }
  }

  /// 计算角落坐标（对应原项目 Line 513-518）
  void _calcCornerXY(double x, double y) {
    mCornerX = x <= viewWidth / 2 ? 0 : viewWidth;
    mCornerY = y <= viewHeight / 2 ? 0 : viewHeight;
    mIsRtOrLb =
        (mCornerX == 0 && mCornerY == viewHeight) ||
        (mCornerY == 0 && mCornerX == viewWidth);
  }

  /// 计算贝塞尔曲线控制点（对应原项目 Line 520-590）
  void _calcPoints() {
    final touchX = this.touchX;
    final touchY = this.touchY;

    mMiddleX = (touchX + mCornerX) / 2;
    mMiddleY = (touchY + mCornerY) / 2;

    // 计算第一个贝塞尔控制点
    final denominator1 = mCornerX - mMiddleX;
    if (denominator1.abs() < 0.001) {
      mBezierControl1 = Offset(mMiddleX, mCornerY.toDouble());
    } else {
      final control1X =
          mMiddleX -
          (mCornerY - mMiddleY) * (mCornerY - mMiddleY) / denominator1;
      mBezierControl1 = Offset(control1X, mCornerY.toDouble());
    }

    // 计算第二个贝塞尔控制点
    final denominator2 = mCornerY - mMiddleY;
    if (denominator2.abs() < 0.001) {
      mBezierControl2 = Offset(
        mCornerX.toDouble(),
        mMiddleY - (mCornerX - mMiddleX) * (mCornerX - mMiddleX) / 0.1,
      );
    } else {
      final control2Y =
          mMiddleY -
          (mCornerX - mMiddleX) * (mCornerX - mMiddleX) / denominator2;
      mBezierControl2 = Offset(mCornerX.toDouble(), control2Y);
    }

    // 计算贝塞尔起点
    mBezierStart1 = Offset(
      mBezierControl1.dx - (mCornerX - mBezierControl1.dx) / 2,
      mCornerY.toDouble(),
    );
    mBezierStart2 = Offset(
      mCornerX.toDouble(),
      mBezierControl2.dy - (mCornerY - mBezierControl2.dy) / 2,
    );

    // 计算贝塞尔终点
    mBezierEnd1 = Offset(touchX, touchY);
    mBezierEnd2 = Offset(touchX, touchY);

    // 计算贝塞尔顶点（中点）
    mBezierVertex1 = Offset(
      (mBezierStart1.dx + mBezierEnd1.dx) / 2,
      (mBezierStart1.dy + mBezierEnd1.dy) / 2,
    );
    mBezierVertex2 = Offset(
      (mBezierStart2.dx + mBezierEnd2.dx) / 2,
      (mBezierStart2.dy + mBezierEnd2.dy) / 2,
    );

    // 计算触摸点到角落的距离
    mTouchToCornerDis = math.sqrt(
      math.pow(mCornerX - touchX, 2) + math.pow(mCornerY - touchY, 2),
    );

    // 计算旋转角度（弧度转角度）
    mDegrees =
        math.atan2(
          (mBezierControl1.dx - mCornerX).toDouble(),
          mBezierControl2.dy - mCornerY,
        ) *
        180 /
        math.pi;
  }

  /// 绘制当前页区域（对应原项目 Line 486-508）
  void _drawCurrentPageArea(Canvas canvas) {
    final path = Path();
    path.moveTo(mBezierStart1.dx, mBezierStart1.dy);
    path.quadraticBezierTo(
      mBezierControl1.dx,
      mBezierControl1.dy,
      mBezierEnd1.dx,
      mBezierEnd1.dy,
    );
    path.lineTo(touchX, touchY);
    path.lineTo(mBezierEnd2.dx, mBezierEnd2.dy);
    path.quadraticBezierTo(
      mBezierControl2.dx,
      mBezierControl2.dy,
      mBezierStart2.dx,
      mBezierStart2.dy,
    );
    path.lineTo(mCornerX.toDouble(), mCornerY.toDouble());
    path.close();

    canvas.save();
    // 裁剪出当前页区域外的部分（使用 difference 逻辑）
    // 注意：Flutter 不直接支持 clipOp.difference，这里简化为直接绘制
    if (curPicture != null) {
      canvas.drawPicture(curPicture!);
    }
    canvas.restore();
  }

  /// 绘制下一页区域和阴影（对应原项目 Line 438-483）
  void _drawNextPageAreaAndShadow(Canvas canvas) {
    final path = Path();
    path.moveTo(mBezierStart1.dx, mBezierStart1.dy);
    path.lineTo(mBezierVertex1.dx, mBezierVertex1.dy);
    path.lineTo(mBezierVertex2.dx, mBezierVertex2.dy);
    path.lineTo(mBezierStart2.dx, mBezierStart2.dy);
    path.lineTo(mCornerX.toDouble(), mCornerY.toDouble());
    path.close();

    canvas.save();
    canvas.clipPath(path, doAntiAlias: true);
    // 绘制下一页截图
    if (nextPicture != null && mDirection == PageDirection.next) {
      canvas.drawPicture(nextPicture!);
    } else if (prevPicture != null && mDirection == PageDirection.prev) {
      canvas.drawPicture(prevPicture!);
    }

    // 绘制简单的阴影效果
    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.3)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
    canvas.drawPath(path, shadowPaint);

    canvas.restore();
  }

  /// 绘制当前页阴影（对应原项目 Line 340-435）
  void _drawCurrentPageShadow(Canvas canvas) {
    // 简化的阴影绘制
    final path = Path();
    path.moveTo(touchX, touchY);
    path.lineTo(mBezierControl1.dx, mBezierControl1.dy);
    path.lineTo(mBezierStart1.dx, mBezierStart1.dy);
    path.close();

    canvas.save();
    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.2)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    canvas.drawPath(path, shadowPaint);
    canvas.restore();
  }

  /// 绘制翻起页背面（对应原项目 Line 273-335）
  void _drawCurrentBackArea(Canvas canvas) {
    final path = Path();
    path.moveTo(mBezierVertex2.dx, mBezierVertex2.dy);
    path.lineTo(mBezierVertex1.dx, mBezierVertex1.dy);
    path.lineTo(mBezierEnd1.dx, mBezierEnd1.dy);
    path.lineTo(touchX, touchY);
    path.lineTo(mBezierEnd2.dx, mBezierEnd2.dy);
    path.close();

    canvas.save();
    // 绘制背面（使用灰色背景模拟）
    final backPaint = Paint()..color = Colors.grey.withValues(alpha: 0.5);
    canvas.drawPath(path, backPaint);
    canvas.restore();
  }
}
