import 'package:flutter/material.dart';
import '../entities/page_direction.dart';
import '../read_view_state_interface.dart';
import 'package:legado_flutter/ui/localization_config.dart'; // AppStrings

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
  void startScroll(
    double startX,
    double startY,
    double dx,
    double dy,
    int animationSpeed,
  ) {
    final duration = dx != 0
        ? (animationSpeed * dx.abs() / viewWidth).toInt()
        : (animationSpeed * dy.abs() / viewHeight).toInt();

    _animationController?.dispose();
    _animationController = AnimationController(
      duration: Duration(milliseconds: duration.clamp(100, 1000)),
      vsync: readView as TickerProvider, // 需要 ReadView 实现 TickerProvider
    );

    _animation =
        Tween<double>(begin: 0.0, end: 1.0).animate(_animationController!)
          ..addListener(() {
            // 对应原项目 PageDelegate.computeScroll Line 100-101
            // 在动画过程中更新触摸点位置
            if (_animation != null) {
              final progress = _animation!.value;
              final currX = startX + dx * progress;
              final currY = startY + dy * progress;
              readView.setTouchPoint(currX, currY);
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
    // 对应原项目 Line 161: readView.pageFactory.hasPrev()
    final hasPrev = readView.pageFactory.hasPrev();
    if (!hasPrev) {
      // 对应原项目 Line 163-166: 显示 Snackbar
      // TODO: 在非 Widget 环境中无法获取翻译，暂时使用硬编码文本
      readView.showSnackBar('没有上一页');
    }
    return hasPrev;
  }

  /// 判断是否有下一页（对应原项目 Line 174-184）
  bool hasNext() {
    // 对应原项目 Line 175: readView.pageFactory.hasNext()
    final hasNext = readView.pageFactory.hasNext();
    if (!hasNext) {
      // 对应原项目 Line 177: readView.callBack.autoPageStop()
      // 注意：callBack 由外部传入，需要确保已实现 autoPageStop()
      // 这里无法直接调用，因为 PageDelegate 没有访问 callBack 的途径
      // 实际使用时，ReadView 应该在检测到 hasNext() 返回 false 时调用 callBack.autoPageStop()

      // 对应原项目 Line 178-181: 显示 Snackbar
      // TODO: 在非 Widget 环境中无法获取翻译，暂时使用硬编码文本
      readView.showSnackBar('没有下一页');
    }
    return hasNext;
  }

  /// 关闭 Snackbar（对应原项目 Line 186-191）
  void dismissSnackBar() {
    // 实现 Snackbar 关闭（需要在 ReadView 中实现）
  }

  /// 异步重绘（对应原项目 Line 193-202）
  void postInvalidate() {
    // 对应原项目 Line 194: if (isStarted && isRunning && this is HorizontalPageDelegate)
    // 注意：由于循环依赖问题，这里不检查具体类型
    // 只有 HorizontalPageDelegate 及其子类重写了 setBitmap() 方法，所以调用是安全的
    if (isStarted && isRunning) {
      // 对应原项目 Line 195-200: readView.post { ... }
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
    // 清理资源
  }
}
