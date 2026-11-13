import 'package:material_ui/material_ui.dart';

import 'horizontal_page_delegate.dart';

import 'package:legava/view_models/read/page/entities/page_direction.dart';

/// 封面翻页代理 - 对应原 Android 项目的 CoverPageDelegate.kt
class CoverPageDelegate extends HorizontalPageDelegate {
  // 阴影 Paint 缓存（避免每帧创建新 Paint 对象）
  // shader 依赖 viewHeight，每次绘制只更新 shader，复用 Paint 对象
  // 对应原项目 PaintPool 的复用思想（Flutter 优化方案：实例字段缓存）
  final Paint _shadowPaint = Paint();

  CoverPageDelegate(super.readView);

  @override
  void onDraw(Canvas canvas) {
    // 对应原项目 CoverPageDelegate.onDraw Line 22-53
    if (!isRunning) return;

    // 位移限制在一屏之内：来回拖动时手指可能拖出 ±一屏，
    // 那样两页会被画到几乎相同的位置 —— 就是「上下文本穿透重叠」。
    final width = viewWidth.toDouble();
    final offsetX = (touchX - startX).clamp(-width, width);

    // 本次手势没有可翻的页时（方向未判定 / 手指反向越过起点 /
    // 相邻页为空），**什么都不画**：动画层保持透明，下面真实的页面
    // Widget 照常显示当前页。先画背景再 return 会把当前页盖成空白。
    final neighbour = mDirection == PageDirection.next
        ? nextTextPage
        : mDirection == PageDirection.prev
        ? prevTextPage
        : null;
    if (neighbour == null ||
        mDirection == PageDirection.none ||
        (mDirection == PageDirection.next && offsetX > 0) ||
        (mDirection == PageDirection.prev && offsetX < 0)) {
      return;
    }

    drawPageBackground(canvas);

    final distanceX = offsetX > 0 ? offsetX - viewWidth : offsetX + viewWidth;

    if (mDirection == PageDirection.prev) {
      // 先绘制当前页（静止在原位，含 header/footer）
      // 原项目靠 ReadView 子 View 透出当前页，Flutter 中 drawPageBackground
      // 已遮住底层 curPageWidget，需在此补画，否则 PREV 退化为 slide 观感
      drawFullPage(canvas, curTextPage);

      if (offsetX <= viewWidth) {
        // 绘制上一页并添加平移
        // 对应原项目 canvas.withTranslation(distanceX) { prevRecorder.draw(canvas) }
        // 原项目 prevRecorder 是截图 Bitmap，自带不透明背景色；
        // Flutter 中 drawFullPage 不绘制背景，需先填充背景色，
        // 否则移动中的上一页透明，露出下方当前页文字
        canvas.save();
        canvas.translate(distanceX.toDouble(), 0);
        drawPageBackground(canvas);
        drawFullPage(canvas, prevTextPage);
        canvas.restore();
        _addShadow(distanceX.toDouble(), canvas);
      } else {
        // 拖过一整屏：上一页铺满全屏。
        // 必须先填背景色 —— drawFullPage 不画背景，直接画会和下面的
        // 当前页文字叠在一起（「上下文本穿透重叠」就是这么来的）。
        canvas.save();
        canvas.translate(0, 0);
        drawPageBackground(canvas);
        drawFullPage(canvas, prevTextPage);
        canvas.restore();
      }
    } else if (mDirection == PageDirection.next) {
      final height = viewHeight.toDouble();

      // 裁剪并绘制下一页（对应原项目 canvas.withClip(...) { nextRecorder.draw(this) }）
      canvas.save();
      canvas.clipRect(Rect.fromLTRB(width + offsetX, 0, width, height));
      drawFullPage(canvas, nextTextPage);
      canvas.restore();

      // 绘制当前页并添加平移
      // 对应原项目 canvas.withTranslation(distanceX - viewWidth) { curRecorder.draw(this) }
      // 原项目 curRecorder 是截图 Bitmap，自带不透明背景色；
      // Flutter 中 drawFullPage 不绘制背景，需先填充背景色，
      // 否则移动中的当前页透明，露出下方下一页文字
      canvas.save();
      canvas.translate(distanceX - width, 0);
      drawPageBackground(canvas);
      drawFullPage(canvas, curTextPage);
      canvas.restore();

      _addShadow(distanceX, canvas);
    }
  }

  void _addShadow(double left, Canvas canvas) {
    if (left == 0) return;

    final dx = left < 0 ? left + viewWidth : left;

    // 绘制阴影
    canvas.save();
    canvas.translate(dx, 0);

    // 复用 _shadowPaint，仅更新 shader（避免每帧创建新 Paint）
    _shadowPaint.shader = const LinearGradient(
      end: Alignment.centerRight,
      colors: [Color(0x66111111), Color(0x00000000)],
    ).createShader(Rect.fromLTWH(0, 0, 30, viewHeight.toDouble()));

    canvas.drawRect(
      Rect.fromLTWH(0, 0, 30, viewHeight.toDouble()),
      _shadowPaint,
    );

    canvas.restore();
  }

  @override
  void onAnimStop() {
    if (!isCancel) {
      // fillPage 返回 false = 相邻页不存在（首页往前 / 末页往后）：
      // 动画已停在「翻过去」的位置而那一页不存在，画面会保持空白。
      // 立刻清方向并失效重绘，让静态层把当前页画回来。
      if (!readView.fillPage(mDirection)) {
        mDirection = PageDirection.none;
        readView.invalidate();
      }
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
