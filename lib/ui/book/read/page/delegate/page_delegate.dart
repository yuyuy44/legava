import 'package:material_ui/material_ui.dart';

import 'package:legava/view_models/read/page/entities/page_direction.dart';

import '../read_view_state_interface.dart';
import 'horizontal_page_delegate.dart';

// AppStrings

/// 翻页代理抽象类 - 对应原 Android 项目的 PageDelegate.kt
abstract class PageDelegate {
  final ReadViewStateInterface readView;

  // 动画控制器（替代 Android 的 Scroller）
  AnimationController? _animationController;
  Animation<double>? _animation;

  // Scroller getter（供子类访问）
  AnimationController? get scroller => _animationController;

  PageDelegate(this.readView);

  // 触碰点（从 readView 获取）
  double get startX => readView.startX;
  double get startY => readView.startY;
  double get lastX => readView.lastX;
  double get lastY => readView.lastY;
  double get touchX => readView.touchX;
  double get touchY => readView.touchY;

  // 页面视图（对应原项目 Line 32-34）
  dynamic get nextPage => readView.nextPage;
  dynamic get curPage => readView.curPage;
  dynamic get prevPage => readView.prevPage;

  // 视图尺寸
  int viewWidth = 0;
  int viewHeight = 0;

  // 状态
  bool isMoved = false;
  bool noNext = true;
  PageDirection mDirection = PageDirection.none;
  bool isCancel = false;
  bool isRunning = false;
  bool isStarted = false;

  /// 设置视图尺寸（对应原项目 Line 94-97）
  void setViewSize(int width, int height) {
    viewWidth = width;
    viewHeight = height;
  }

  /// 开始滚动动画（对应原项目 Line 72-82）
  ///
  /// 动画时长公式：duration = (animationSpeed * |dx|) / viewWidth
  /// 使用 LinearInterpolator（匀速），对齐原项目 Scroller + LinearInterpolator
  void startScroll(
    double startX,
    double startY,
    double dx,
    double dy,
    int animationSpeed,
  ) {
    final width = viewWidth > 0 ? viewWidth : 1;
    final height = viewHeight > 0 ? viewHeight : 1;
    final duration = dx != 0
        ? (animationSpeed * dx.abs() / width).toInt()
        : (animationSpeed * dy.abs() / height).toInt();

    _animationController?.dispose();
    _animationController = AnimationController(
      duration: Duration(milliseconds: duration),
      vsync: readView.vsync,
    );

    _animation =
        Tween<double>(begin: 0.0, end: 1.0).animate(_animationController!)
          ..addListener(() {
            if (_animation != null) {
              final progress = _animation!.value;
              final currX = startX + dx * progress;
              final currY = startY + dy * progress;
              readView.setTouchPoint(currX, currY);
            }
          });

    _animationController!.addStatusListener((status) {
      if (status == AnimationStatus.completed ||
          status == AnimationStatus.dismissed) {
        if (isStarted) {
          // 先同步停止动画绘制，防止 fillPage 修改 pageIndex 后
          // 动画层使用新的页面数据绘制导致抖动
          isRunning = false;
          onAnimStop();
          stopScroll();
        }
      }
    });

    isRunning = true;
    isStarted = true;
    _animationController?.forward();
  }

  /// 停止滚动（对应原项目 Line 84-91）
  void stopScroll() {
    isStarted = false;
    _animationController?.stop();
    // 对应原项目 Line 86-90: readView.post { ... }
    // 使用 Flutter 的 post 方法异步重置状态
    readView.post(() {
      isMoved = false;
      isRunning = false;
      readView.invalidate();
    });
  }

  /// 滚动回调（对应原项目 Line 108）
  void onScroll() {}

  /// 中止动画（子类必须实现）
  void abortAnim();

  /// 动画开始（子类必须实现）
  void onAnimStart(int animationSpeed);

  /// 绘制（子类必须实现）
  void onDraw(Canvas canvas);

  /// 动画停止（子类必须实现）
  void onAnimStop();

  /// 设置位图/截图（子类可选实现）
  void setBitmap() {}

  /// 下一页动画（子类必须实现）
  void nextPageByAnim(int animationSpeed);

  /// 上一页动画（子类必须实现）
  void prevPageByAnim(int animationSpeed);

  /// 按键翻页（对应原项目 Line 122-129）
  void keyTurnPage(PageDirection direction) {
    if (isRunning) return;

    switch (direction) {
      case PageDirection.next:
        nextPageByAnim(100);
        break;
      case PageDirection.prev:
        prevPageByAnim(100);
        break;
      default:
        return;
    }
  }

  /// 设置方向（对应原项目 Line 132-134）
  void setDirection(PageDirection direction) {
    mDirection = direction;
  }

  /// 触摸事件处理（子类必须实现）
  void onTouch(dynamic event); // 需要 PointerEvent 类型支持

  /// 按下事件（对应原项目 Line 144-155）
  void onDown() {
    isMoved = false;
    noNext = false;
    isRunning = false;
    isCancel = false;
    setDirection(PageDirection.none);
  }

  /// 判断是否有上一页（对应原项目 Line 160-169）
  bool hasPrev() {
    final result = readView.pageFactory.hasPrev();
    if (!result) {
      // 对应原项目：显示"没有上一页"提示
      readView.showNoPageTip(false);
    }
    return result;
  }

  /// 判断是否有下一页（对应原项目 Line 174-184）
  bool hasNext() {
    final result = readView.pageFactory.hasNext();
    if (!result) {
      // 对应原项目 Line 177: readView.callBack.autoPageStop()
      readView.autoPageStop();
      // 对应原项目：显示"没有下一页"提示
      readView.showNoPageTip(true);
    }
    return result;
  }

  /// 关闭提示（对应原项目 Line 186-191 dismissSnackBar）
  void dismissSnackBar() {
    readView.dismissNoPageTip();
  }

  /// 异步重绘（对应原项目 Line 193-202）
  ///
  /// 原项目在动画期间每帧调用 setBitmap() 刷新截图（因为是同步的 CanvasRecorder）。
  /// Flutter 截图是异步的，动画期间不需要刷新截图（页面内容不变），
  /// 只需要触发重绘让 onDraw 使用已有的截图即可。
  ///
  /// 对应原项目: 仅当 this is HorizontalPageDelegate 时才执行重绘，
  /// 并在重绘前调用 setBitmap() 刷新截图。
  void postInvalidate() {
    if (isStarted && isRunning && this is HorizontalPageDelegate) {
      readView.post(() {
        if (isStarted && isRunning) {
          setBitmap();
          readView.invalidate();
        }
      });
    }
  }

  /// 销毁回调（对应原项目 Line 204-206）
  void onDestroy() {
    // 释放动画控制器，避免 Ticker 持续注册导致内存泄漏
    _animationController?.dispose();
    _animationController = null;
    _animation = null;
  }
}
