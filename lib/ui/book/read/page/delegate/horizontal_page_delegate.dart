import 'package:flutter/material.dart';

import 'package:legado_flutter/helpers/config/read_book_config.dart';
import '../entities/page_direction.dart';
import '../entities/text_page.dart';
import 'page_delegate.dart';

/// 水平翻页代理基类 - 对应原 Android 项目的 HorizontalPageDelegate.kt
///
/// 这是所有水平翻页效果的基类，包含通用功能
abstract class HorizontalPageDelegate extends PageDelegate {
  HorizontalPageDelegate(super.readView);

  /// 背景色 Paint 缓存（避免每帧创建新 Paint 对象）
  /// color 依赖 ReadBookConfig.backgroundColor，每次绘制只更新 color
  /// 对应原项目 PaintPool 的复用思想（Flutter 优化方案：实例字段缓存）
  final Paint _bgPaint = Paint();

  /// 获取当前页 TextPage
  TextPage? get curTextPage => readView.pageFactory.curPage;

  /// 获取下一页 TextPage
  TextPage? get nextTextPage => readView.pageFactory.nextPage;

  /// 获取上一页 TextPage
  TextPage? get prevTextPage => readView.pageFactory.prevPage;

  /// 绘制页面背景色（对应原项目 PageView.upBg 的 bgMeanColor 底层）
  ///
  /// 动画层直接绘制 TextPage 时，TextPage.drawPage() 只绘制文字不绘制背景色。
  /// 必须先绘制背景色覆盖下方的 curPageWidget，否则动画效果不可见。
  /// 使用 bgMeanColor 与主页面背景、仿真翻页背面保持一致。
  void drawPageBackground(Canvas canvas) {
    // 复用 _bgPaint，仅更新 color（避免每帧创建新 Paint）
    final bgMeanColor = ReadBookConfig.bgMeanColor;
    _bgPaint.color =
        Color(bgMeanColor != 0 ? bgMeanColor : 0xFFFFFFFF);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, viewWidth.toDouble(), viewHeight.toDouble()),
      _bgPaint,
    );
  }

  @override
  void abortAnim() {
    isStarted = false;
    isMoved = false;
    isRunning = false;
    if (scroller != null && scroller!.isAnimating) {
      readView.isAbortAnim = true;
      scroller!.stop();
      if (!isCancel) {
        readView.fillPage(mDirection);
        readView.invalidate();
      }
    } else {
      readView.isAbortAnim = false;
    }
  }

  @override
  void onDraw(Canvas canvas) {
    // 子类必须实现具体的绘制逻辑
  }

  @override
  void onAnimStop() {
    if (!isCancel) {
      readView.fillPage(mDirection);
    }
  }

  @override
  void nextPageByAnim(int animationSpeed) {
    abortAnim();
    if (!hasNext()) return;
    // 先设置起始点，再设置方向，确保 setDirection 中使用正确的 startX
    final y = startY > viewHeight / 2 ? viewHeight.toDouble() * 0.9 : 1.0;
    readView.setStartPoint(viewWidth.toDouble() * 0.9, y, invalidate: false);
    setDirection(PageDirection.next);
    onAnimStart(animationSpeed);
  }

  @override
  void prevPageByAnim(int animationSpeed) {
    abortAnim();
    if (!hasPrev()) return;
    // 先设置起始点，再设置方向，确保 setDirection 中使用正确的 startX
    readView.setStartPoint(0.0, viewHeight.toDouble(), invalidate: false);
    setDirection(PageDirection.prev);
    onAnimStart(animationSpeed);
  }

  @override
  void onTouch(dynamic event) {
    // 对应原项目 HorizontalPageDelegate.onTouch Line 46-60
    // event 可以是 Map<String, dynamic> 或 Offset

    if (event is Map<String, dynamic>) {
      final action = event['action'] as String?;

      switch (action) {
        case 'down':
          // ACTION_DOWN - 中止动画（对应原项目 Line 48-50）
          abortAnim();
          break;

        case 'move':
          // ACTION_MOVE - 处理滚动（对应原项目 Line 52-54）
          final x = event['x'] as double? ?? 0.0;
          final y = event['y'] as double? ?? 0.0;
          _onScroll(x, y);
          break;

        case 'up':
        case 'cancel':
          // 对应原项目 Line 56-58: onAnimStart(defaultAnimationSpeed)
          // 原项目 UP 时直接启动动画，不检查 isMoved
          // 因为即使没有移动，也需要执行回弹/停止动画
          onAnimStart(300);
          break;
      }
    }
  }

  /// 处理滚动事件（对应原项目 HorizontalPageDelegate.onScroll Line 62-110）
  void _onScroll(double x, double y) {
    // 判断是否移动了（对应原项目 Line 80-84）
    if (!isMoved) {
      final deltaX = (x - startX).toInt();
      final deltaY = (y - startY).toInt();
      final distance = deltaX * deltaX + deltaY * deltaY;
      isMoved = distance > readView.slopSquare2;

      if (isMoved) {
        // 判断翻页方向（对应原项目 Line 86-100）
        if (x - startX > 0) {
          // 向右滑动 → 上一页
          if (!hasPrev()) {
            noNext = true;
            return;
          }
          setDirection(PageDirection.prev);
        } else {
          // 向左滑动 → 下一页
          if (!hasNext()) {
            noNext = true;
            return;
          }
          setDirection(PageDirection.next);
        }

        // 更新起始点（对应原项目 Line 101）
        readView.setStartPoint(x, y, invalidate: false);

        // 对应原项目 Line 102-105: isCancel 和 isRunning 立即设置
        isCancel = (mDirection == PageDirection.next) ? (x > lastX) : (x < lastX);
        isRunning = true;
        readView.setTouchPoint(x, y);
        return;
      }
    }

    if (isMoved && !noNext) {
      // 判断是否取消（对应原项目 Line 105）
      isCancel = (mDirection == PageDirection.next) ? (x > lastX) : (x < lastX);
      isRunning = true;

      // 设置触摸点（对应原项目 Line 108）
      readView.setTouchPoint(x, y);
    }
  }
}
