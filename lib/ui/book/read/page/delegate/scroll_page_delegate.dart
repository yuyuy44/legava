import 'package:material_ui/material_ui.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/view_models/read/page/provider/chapter_provider.dart';

import 'horizontal_page_delegate.dart';

import 'dart:async';

/// 简单的速度追踪器 - 对应原 Android 项目的 VelocityTracker
///
/// 记录最近 N 个触摸点及其时间戳，计算 Y 方向速度
class _VelocityTracker {
  final int _maxPoints;
  final List<_PointRecord> _points = [];

  _VelocityTracker() : _maxPoints = 10;

  /// 添加一个触摸点记录
  void addMovement(double x, double y, Duration timestamp) {
    _points.add(_PointRecord(x, y, timestamp));
    if (_points.length > _maxPoints) {
      _points.removeAt(0);
    }
  }

  /// 计算当前 Y 方向速度（像素/秒）
  ///
  /// 对应原项目 VelocityTracker.computeCurrentVelocity(velocityDuration)
  /// 取最近 velocityDuration 毫秒内的点来计算速度
  double computeYVelocity(int velocityDuration) {
    if (_points.length < 2) return 0.0;

    final now = _points.last.timestamp;
    final cutoff = now - Duration(milliseconds: velocityDuration);

    // 找到在时间窗口内的点
    final recentPoints = _points.where((p) => p.timestamp >= cutoff).toList();
    if (recentPoints.length < 2) {
      // 如果窗口内点不够，使用所有点
      recentPoints.clear();
      recentPoints.addAll(_points);
    }
    if (recentPoints.length < 2) return 0.0;

    // 使用线性回归计算速度（更准确）
    final first = recentPoints.first;
    final last = recentPoints.last;
    final timeDelta = (last.timestamp - first.timestamp).inMicroseconds
        .toDouble();
    if (timeDelta <= 0) return 0.0;

    final dy = last.y - first.y;
    // 转换为像素/秒
    return dy / (timeDelta / 1000000.0);
  }

  /// 清除所有记录 - 对应原项目 VelocityTracker.clear()
  void clear() {
    _points.clear();
  }

  /// 回收资源 - 对应原项目 VelocityTracker.recycle()
  void recycle() {
    _points.clear();
  }
}

class _PointRecord {
  final double x;
  final double y;
  final Duration timestamp;

  _PointRecord(this.x, this.y, this.timestamp);
}

/// 滚动翻页代理 - 对应原 Android 项目的 ScrollPageDelegate.kt
class ScrollPageDelegate extends HorizontalPageDelegate {
  ScrollPageDelegate(super.readView);

  // 滑动追踪的时间窗口（对应原项目 velocityDuration = 1000）
  static const int _velocityDuration = 1000;

  // 速度追踪器（对应原项目 mVelocity: VelocityTracker）
  final _VelocityTracker _velocityTracker = _VelocityTracker();

  // 惯性滚动动画控制器
  AnimationController? _flingController;
  Animation<double>? _flingAnimation;

  // 惯性滚动参数
  double _flingStartY = 0.0;
  double _flingVelocityY = 0.0; // 像素/秒

  // 对应原项目 noAnim 标志
  //
  // 原为恒 false 的实例字段（全仓无任何赋值），导致用户开启
  // AppConfig.noAnimScrollPage 开关后**完全无效**。
  // 改为直接读 prefs，与其他设置保持"prefs 为唯一数据源"的一致口径。
  bool get noAnim => AppConfig.instance.noAnimScrollPage;

  // 对应原项目 slopSquare = readView.pageSlopSquare2
  int get _slopSquare => readView.slopSquare2;

  @override
  void onAnimStart(int animationSpeed) {
    // 对应原项目 Line 23-29: readView.onScrollAnimStart() + fling()
    readView.onScrollAnimStart();

    // 获取当前 Y 速度并启动惯性滚动
    _flingVelocityY = _velocityTracker.computeYVelocity(_velocityDuration);

    // 对应原项目 fling(0, touchY.toInt(), 0, mVelocity.yVelocity.toInt(),
    //   0, 0, -10 * viewHeight, 10 * viewHeight)
    _startFling(
      startY: touchY,
      velocityY: _flingVelocityY,
      minY: -10.0 * viewHeight,
      maxY: 10.0 * viewHeight,
      animationSpeed: animationSpeed,
    );
  }

  @override
  void onAnimStop() {
    // 对应原项目 Line 32-34: readView.onScrollAnimStop()
    readView.onScrollAnimStop();
  }

  @override
  void onTouch(dynamic event) {
    // 对应原项目 ScrollPageDelegate.onTouch Line 36-64
    if (event is! Map<String, dynamic>) return;

    final action = event['action'] as String?;

    // 对应原项目 ACTION_POINTER_DOWN / ACTION_POINTER_UP 处理
    // Flutter 中多点触控由 GestureDetector 处理，此处简化

    switch (action) {
      case 'down':
        // 对应原项目 ACTION_DOWN Line 51-53
        abortAnim();
        _velocityTracker.clear();
        break;

      case 'move':
        // 对应原项目 ACTION_MOVE -> onScroll(event) Line 56-57
        final x = event['x'] as double? ?? 0.0;
        final y = event['y'] as double? ?? 0.0;
        _onScrollEvent(x, y);
        break;

      case 'up':
      case 'cancel':
        // 对应原项目 ACTION_UP/CANCEL Line 60-62
        onAnimStart(readView.defaultAnimationSpeed);
        break;
    }
  }

  /// 处理滚动事件 - 对应原项目 ScrollPageDelegate.onScroll(event) Line 74-96
  void _onScrollEvent(double pointX, double pointY) {
    // 对应原项目 mVelocity.addMovement(event) + computeCurrentVelocity
    _velocityTracker.addMovement(
      pointX,
      pointY,
      Duration(milliseconds: DateTime.now().millisecondsSinceEpoch),
    );

    // 对应原项目 Line 81-83: if (isMoved || readView.isLongScreenShot())
    // Flutter 中暂无 isLongScreenShot，仅判断 isMoved
    if (isMoved) {
      readView.setTouchPoint(pointX, pointY, invalidate: false);
    }

    // 对应原项目 Line 84-92: 判断是否开始移动
    if (!isMoved) {
      final deltaX = (pointX - startX).toInt();
      final deltaY = (pointY - startY).toInt();
      final distance = deltaX * deltaX + deltaY * deltaY;
      isMoved = distance > _slopSquare;

      if (isMoved) {
        // 对应原项目 Line 90: readView.setStartPoint(event.x, event.y, false)
        readView.setStartPoint(pointX, pointY, invalidate: false);
      }
    }

    // 对应原项目 Line 93-95
    if (isMoved) {
      isRunning = true;
    }
  }

  @override
  void onScroll() {
    // 对应原项目 ScrollPageDelegate.onScroll Line 66-68
    final scrollDistance = (touchY - lastY).toInt();
    curPage?.scroll(scrollDistance);
  }

  @override
  void onDraw(Canvas canvas) {
    // 对应原项目 Line 70-72: onDraw 为空
    // 实际滚动在 curPage.scroll() 中处理
  }

  @override
  void setBitmap() {}

  /// 启动惯性滚动 - 对应原项目 PageDelegate.fling() Line 62-70
  void _startFling({
    required double startY,
    required double velocityY,
    required double minY,
    required double maxY,
    required int animationSpeed,
  }) {
    // 清理之前的动画
    _cleanupFling();

    // 如果速度太小，不启动惯性滚动
    if (velocityY.abs() < 50) {
      // 速度太小，直接停止
      onAnimStop();
      stopScroll();
      return;
    }

    // 限制目标范围
    double clampedVelocity = velocityY;
    if (clampedVelocity < minY) clampedVelocity = minY;
    if (clampedVelocity > maxY) clampedVelocity = maxY;

    // 计算惯性滚动距离和持续时间
    // 使用物理模型：距离 = 初速度 * 时间 - 0.5 * 减速度 * 时间^2
    // 减速度取屏幕相关的摩擦系数
    final friction = 0.015 * viewHeight; // 摩擦系数
    final absVelocity = clampedVelocity.abs();
    final duration = (absVelocity / friction * 1000).clamp(100, 800).toInt();

    _flingStartY = startY;
    _flingVelocityY = clampedVelocity;

    _flingController = AnimationController(
      duration: Duration(milliseconds: duration),
      vsync: readView.vsync,
    );

    // 使用减速曲线模拟惯性滚动
    _flingAnimation = CurvedAnimation(
      parent: _flingController!,
      curve: Curves.decelerate,
    )..addListener(_onFlingTick);

    isRunning = true;
    isStarted = true;
    unawaited(
      _flingController!.forward().then((_) {
        // 动画结束 - 对应原项目 computeScroll 中 scroller 不再 computeScrollOffset 的情况
        _onFlingComplete();
      }),
    );
  }

  /// 惯性滚动每帧回调 - 对应原项目 computeScroll Line 99-101
  void _onFlingTick() {
    if (_flingController == null || _flingAnimation == null) return;

    final progress = _flingAnimation!.value;
    // 使用减速曲线计算当前位置
    // decelerate curve: 1 - (1-t)^2
    final decelProgress = 1.0 - (1.0 - progress) * (1.0 - progress);

    // 计算当前 Y 位置
    // 总距离 = 速度 * 持续时间(秒) / 2 (因为减速)
    final durationSeconds = _flingController!.duration!.inMilliseconds / 1000.0;
    final totalDistance = _flingVelocityY * durationSeconds / 2;
    final currentY = _flingStartY + totalDistance * decelProgress;

    // 对应原项目 Line 100-101:
    // readView.setTouchPoint(scroller.currX.toFloat(), scroller.currY.toFloat())
    readView.setTouchPoint(0.0, currentY);
  }

  /// 惯性滚动完成回调 - 对应原项目 computeScroll Line 102-105
  void _onFlingComplete() {
    if (isStarted) {
      onAnimStop();
      stopScroll();
    }
    _cleanupFling();
  }

  /// 清理惯性滚动资源
  void _cleanupFling() {
    _flingAnimation?.removeListener(_onFlingTick);
    _flingController?.dispose();
    _flingController = null;
    _flingAnimation = null;
  }

  /// 对应原项目 ScrollPageDelegate.computeScroll Line 98-105
  /// Flutter 中惯性滚动由 AnimationController 驱动，不需要手动 computeScroll
  /// 此处保留空实现以保持接口一致性
  void computeScroll() {}

  @override
  void onDestroy() {
    // 对应原项目 Line 107-110: super.onDestroy() + mVelocity.recycle()
    super.onDestroy();
    _velocityTracker.recycle();
    _cleanupFling();
  }

  @override
  void abortAnim() {
    // 对应原项目 ScrollPageDelegate.abortAnim Line 112-123
    readView.onScrollAnimStop();
    isStarted = false;
    isMoved = false;
    isRunning = false;

    // 对应原项目: if (!scroller.isFinished) { ... }
    if (_flingController != null && _flingController!.isAnimating) {
      readView.isAbortAnim = true;
      _flingController!.stop();
      _cleanupFling();
    } else {
      readView.isAbortAnim = false;
    }

    // 也中止父类的动画
    scroller?.stop();
  }

  @override
  void nextPageByAnim(int animationSpeed) {
    // 对应原项目 ScrollPageDelegate.nextPageByAnim Line 125-136
    if (readView.isAbortAnim) {
      readView.isAbortAnim = false;
      return;
    }
    if (noAnim) {
      curPage?.scroll(calcNextPageOffset());
      return;
    }
    readView.setStartPoint(0.0, 0.0, invalidate: false);
    startScroll(0, 0, 0, calcNextPageOffset().toDouble(), animationSpeed);
  }

  @override
  void prevPageByAnim(int animationSpeed) {
    // 对应原项目 ScrollPageDelegate.prevPageByAnim Line 138-149
    if (readView.isAbortAnim) {
      readView.isAbortAnim = false;
      return;
    }
    if (noAnim) {
      curPage?.scroll(calcPrevPageOffset());
      return;
    }
    readView.setStartPoint(0.0, 0.0, invalidate: false);
    startScroll(0, 0, 0, calcPrevPageOffset().toDouble(), animationSpeed);
  }

  /// 计算点击翻页保留一行的滚动距离（下一页）
  /// 对应原项目 ScrollPageDelegate.calcNextPageOffset Line 155-169
  ///
  /// 图片页使用可视高度作为滚动距离
  int calcNextPageOffset() {
    final visibleHeight = ChapterProvider.visibleHeight;
    final book = readView.book;
    if (book == null || book.isImage) {
      return -visibleHeight;
    }
    final visiblePage = readView.getCurVisiblePage();
    final isTextStyle =
        book.getImageStyle()?.equalsIgnoreCase(Book.imgStyleText) ?? false;
    if (!isTextStyle && visiblePage.hasImageOrEmpty()) {
      return -visibleHeight;
    }
    final lastLineTop = visiblePage.lines.last.lineTop.toInt();
    final offset = lastLineTop - ChapterProvider.paddingTop;
    return -offset;
  }

  /// 计算点击翻页保留一行的滚动距离（上一页）
  /// 对应原项目 ScrollPageDelegate.calcPrevPageOffset Line 171-185
  int calcPrevPageOffset() {
    final visibleHeight = ChapterProvider.visibleHeight;
    final book = readView.book;
    if (book == null || book.isImage) {
      return visibleHeight;
    }
    final visiblePage = readView.getCurVisiblePage();
    final isTextStyle =
        book.getImageStyle()?.equalsIgnoreCase(Book.imgStyleText) ?? false;
    if (!isTextStyle && visiblePage.hasImageOrEmpty()) {
      return visibleHeight;
    }
    final firstLineBottom = visiblePage.lines.first.lineBottom.toInt();
    final offset =
        visibleHeight - (firstLineBottom - ChapterProvider.paddingTop);
    return offset;
  }
}

/// String 扩展：忽略大小写比较
extension _StringExtension on String {
  bool equalsIgnoreCase(String other) {
    return toLowerCase() == other.toLowerCase();
  }
}
