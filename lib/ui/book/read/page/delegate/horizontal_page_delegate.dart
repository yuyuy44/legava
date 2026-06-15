import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../entities/page_direction.dart';
import 'page_delegate.dart';

/// 水平翻页代理基类 - 对应原 Android 项目的 HorizontalPageDelegate.kt
///
/// 这是所有水平翻页效果的基类，包含截图录制器等通用功能
abstract class HorizontalPageDelegate extends PageDelegate {
  // Canvas 录制器（对应原项目 Line 11-13）
  late ui.PictureRecorder curRecorder;
  late ui.PictureRecorder prevRecorder;
  late ui.PictureRecorder nextRecorder;

  // 录制的 Picture
  ui.Picture? curPicture;
  ui.Picture? prevPicture;
  ui.Picture? nextPicture;

  // 截图进行中标志，防止并发截图导致 recorder 被替换
  bool _isScreenshotting = false;

  HorizontalPageDelegate(super.readView) {
    // 初始化 Canvas 录制器（对应原项目 Line 11-13）
    curRecorder = ui.PictureRecorder();
    prevRecorder = ui.PictureRecorder();
    nextRecorder = ui.PictureRecorder();
  }

  /// 设置翻页方向（对应原项目 HorizontalPageDelegate.setDirection Line 16-19）
  /// 原项目在 setDirection 中调用 setBitmap() 截图
  @override
  void setDirection(PageDirection direction) {
    super.setDirection(direction);
    // 对应原项目：方向确定后立即截图
    // Flutter 截图是异步的，asyncSetBitmap 完成后会触发 invalidate 重绘
    // none 方向不需要截图（对应原项目 setBitmap 中 default 分支 break）
    if (direction != PageDirection.none) {
      setBitmap();
    }
  }

  /// 设置位图/截图（对应原项目 Line 21-35）
  @override
  void setBitmap() {
    // 注意：Flutter 的 screenshot 是异步的，但 setBitmap 是同步方法
    // 解决方案：启动异步任务，完成后触发重绘
    asyncSetBitmap();
  }

  /// 异步截图（供子类调用，对应原项目 CanvasRecorder 截图流程）
  Future<void> asyncSetBitmap() async {
    // 防止并发截图
    if (_isScreenshotting) return;
    _isScreenshotting = true;

    // 先清空旧的 Picture（对应原项目 Line 37-44）
    upRecorder();

    // 调用 ReadView State 的 screenshotPage 方法
    await readView.screenshotPage(mDirection, this);

    // 截图完成后，结束录制并保存 Picture
    endRecording();

    _isScreenshotting = false;

    // 刷新视图
    readView.invalidate();
  }

  /// 结束录制并保存 Picture（对应原项目 CanvasRecorder 的使用方式）
  ///
  /// 只对实际被截图（有 Canvas 绑定）的 recorder 调用 endRecording()
  /// 避免对未绘制过的 recorder 调用 endRecording() 抛出异常
  void endRecording() {
    // 根据方向确定哪些 recorder 被使用
    // PREV: prevRecorder + curRecorder
    // NEXT: nextRecorder + curRecorder
    final usedRecorders = <ui.PictureRecorder>[];
    switch (mDirection) {
      case PageDirection.prev:
        usedRecorders.add(prevRecorder);
        usedRecorders.add(curRecorder);
        break;
      case PageDirection.next:
        usedRecorders.add(nextRecorder);
        usedRecorders.add(curRecorder);
        break;
      default:
        break;
    }

    for (final recorder in usedRecorders) {
      try {
        final picture = recorder.endRecording();
        if (identical(recorder, prevRecorder)) {
          prevPicture = picture;
        } else if (identical(recorder, curRecorder)) {
          curPicture = picture;
        } else if (identical(recorder, nextRecorder)) {
          nextPicture = picture;
        }
      } catch (e) {
        // recorder 未被绘制过，跳过
      }
    }
  }

  /// 更新录制器（对应原项目 Line 37-44）
  void upRecorder() {
    // 回收旧的 Picture
    curPicture?.dispose();
    prevPicture?.dispose();
    nextPicture?.dispose();

    // 创建新的 PictureRecorder
    curRecorder = ui.PictureRecorder();
    prevRecorder = ui.PictureRecorder();
    nextRecorder = ui.PictureRecorder();

    // 清空 Picture 引用
    curPicture = null;
    prevPicture = null;
    nextPicture = null;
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
    setDirection(PageDirection.next);
    final y = startY > viewHeight / 2 ? viewHeight.toDouble() * 0.9 : 1.0;
    readView.setStartPoint(viewWidth.toDouble() * 0.9, y, invalidate: false);
    asyncSetBitmap().then((_) => onAnimStart(animationSpeed));
  }

  @override
  void prevPageByAnim(int animationSpeed) {
    abortAnim();
    if (!hasPrev()) return;
    setDirection(PageDirection.prev);
    readView.setStartPoint(0.0, viewHeight.toDouble(), invalidate: false);
    asyncSetBitmap().then((_) => onAnimStart(animationSpeed));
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
        // 原项目截图是同步的，isRunning 立即生效
        // Flutter 截图是异步的，但 isRunning 仍需立即设置
        // onDraw 中会检查截图是否为 null，null 时跳过绘制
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
