import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:legava/view_models/read/page/entities/page_direction.dart';

import 'read_view_state_interface.dart'; // ReadViewStateInterface

import 'package:legava/constants/page_anim.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/config/read_book_config.dart';
import 'package:legava/helpers/config/theme_config.dart'; // ThemeConfig.getAccentColor
import 'package:legava/utils/canvasrecorder/canvas_recorder.dart';

/// 自动翻页 - 对应原 Android 项目的 AutoPager.kt
///
/// 支持两种自动翻页模式：
/// 1. 普通模式：进度条从页面顶部逐渐向底部增长（裁剪区域逐渐扩大），
///    到达底部时翻页。使用 AnimationController 驱动平滑动画。
/// 2. 墨水屏模式：固定延时后直接翻页（无动画）。
class AutoPager {
  /// 阅读视图（_ReadViewState 是私有类，通过其公开接口访问）
  ///
  /// 此前用 `dynamic`：方法/属性名写错时编译期无法发现，只在运行时抛
  /// NoSuchMethodError —— upSelectAble、height 两处崩溃都源于此。
  final ReadViewStateInterface readView;

  int progress = 0;
  bool isRunning = false;
  bool _isPausing = false;
  bool _isEInkMode = false;
  double scrollOffsetRemain = 0.0;
  int scrollOffset = 0;
  int lastTimeMillis = 0;

  CanvasRecorder canvasRecorder = CanvasRecorder(); // 对应原项目 Line 26
  bool _isRecording = false; // 标记是否正在录制

  // AnimationController 用于进度条模式（非滚动、非墨水屏）
  AnimationController? _progressController;

  // 墨水屏模式定时器
  Timer? _eInkTimer;

  /// 秒级倒计时回调 (elapsed, total)，对应上游 AutoPager.countdownListener
  void Function(int elapsed, int total)? countdownListener;

  Timer? _countdownTimer;
  int _elapsedSeconds = 0;
  int _totalSeconds = 0;
  bool _showCountdown = false;
  int _crossChapterRetries = 0;

  // 进度线画笔（对应原项目 private val paint by lazy { Paint() }）
  final Paint _paint = Paint()..strokeWidth = 1.0;

  AutoPager(this.readView);

  /// 设置 TickerProvider，用于 AnimationController 的 vsync
  /// 必须在 start() 之前调用（非墨水屏模式下）
  /// 如果未设置，会尝试将 readView 作为 TickerProvider 使用
  void setVsync(TickerProvider vsync) {
    _vsync = vsync;
  }

  TickerProvider? _vsync;

  /// 开始自动翻页（对应原项目 Line 30-41）
  void start() {
    if (isRunning) return;

    isRunning = true;
    _isEInkMode = AppConfig.instance.isEInkMode; // 对应原项目 Line 32
    _showCountdown =
        _isEInkMode ||
        ReadBookConfig.durConfig.curPageAnim() == PageAnim.eInkPageAnim;
    _totalSeconds = ReadBookConfig.instance.autoReadSpeed;
    _elapsedSeconds = 0;
    _crossChapterRetries = 0;
    _syncCountdown();
    _startCountdownTicker();

    // 禁用文本选择
    //
    // 方法名是 updateSelectAble（PageViewState），不是原项目 Kotlin 的
    // upSelectAble。readView 是 dynamic，方法名写错编译期查不出来，
    // 只在自动翻页启动时抛 NoSuchMethodError。
    readView.curPage?.updateSelectAble(false);

    if (_isEInkMode) {
      // E-Ink 模式：延时翻页（对应原项目 Line 35）
      _scheduleEInkPageTurn();
    } else {
      // 普通模式：进度条动画
      // 原先取 AppColors.accent（固定 #AD1457），不跟随用户选择的主题色；
      // 注释本身写的就是 ThemeStore.accentColor，改为动态读取。
      _paint.color = Color(ThemeConfig.getAccentColor());
      lastTimeMillis = DateTime.now().millisecondsSinceEpoch;
      _ensureVsync();
      _startProgressAnimation();
      readView.invalidate();
    }
  }

  /// 停止自动翻页（对应原项目 Line 43-55）
  void stop() {
    if (!isRunning) return;

    isRunning = false;
    _isPausing = false;
    _isEInkMode = false;
    _stopCountdownTicker();
    _elapsedSeconds = 0;
    _syncCountdown();

    // 对应原项目 readView.removeCallbacks(this)
    _eInkTimer?.cancel();
    _eInkTimer = null;

    _disposeProgressController();

    // 恢复文本选择
    readView.curPage?.updateSelectAble(AppConfig.instance.textSelectAble);
    readView.invalidate();

    reset();
    canvasRecorder.recycle(); // 对应原项目 Line 54
  }

  /// 暂停自动翻页（对应原项目 Line 57-63）
  void pause() {
    if (!isRunning) return;

    _isPausing = true;
    _stopCountdownTicker();

    // 对应原项目 readView.removeCallbacks(this)
    _eInkTimer?.cancel();
    _eInkTimer = null;

    // 暂停进度条动画（保留当前进度，不重置）
    _progressController?.stop(canceled: false);
  }

  /// 恢复自动翻页（对应原项目 Line 65-76）
  void resume() {
    if (!isRunning) return;

    _isPausing = false;
    _startCountdownTicker();

    if (_isEInkMode) {
      _scheduleEInkPageTurn(); // 对应原项目 Line 71
    } else {
      lastTimeMillis = DateTime.now().millisecondsSinceEpoch;
      _progressController?.forward();
      readView.invalidate();
    }
  }

  /// 重置（对应原项目 Line 78-88）
  void reset() {
    _elapsedSeconds = 0;
    _totalSeconds = ReadBookConfig.instance.autoReadSpeed;
    _crossChapterRetries = 0;
    _syncCountdown();
    if (_isEInkMode) {
      _eInkTimer?.cancel();
      _scheduleEInkPageTurn(); // 对应原项目 Line 81
    } else {
      progress = 0;
      scrollOffsetRemain = 0.0;
      scrollOffset = 0;
      canvasRecorder.invalidate(); // 对应原项目 Line 86
      _restartProgressAnimation();
    }
  }

  /// 更新录制器（对应原项目 Line 90-93）
  void upRecorder() {
    canvasRecorder.recycle(); // 对应原项目 Line 91
    canvasRecorder = CanvasRecorder(); // 对应原项目 Line 92
  }

  /// 绘制（对应原项目 Line 95-124）
  void onDraw(Canvas canvas, Size size) {
    if (!isRunning) return;
    if (_isEInkMode) {
      // 上游 view_book_page.xml pb_auto_page_countdown：页脚上方 2dp 秒级倒计时条
      if (_showCountdown && _totalSeconds > 0) {
        final y = size.height - readView.pageFooterHeight - 2;
        final ratio = (_elapsedSeconds / _totalSeconds).clamp(0.0, 1.0);
        final barPaint = Paint()
          ..color = Color(ThemeConfig.getAccentColor())
          ..style = PaintingStyle.fill;
        canvas.drawRect(Rect.fromLTWH(0, y, size.width * ratio, 2), barPaint);
      }
      return;
    }

    if (readView.isScroll) {
      // 滚动模式
      if (!_isPausing) {
        readView.curPage?.scroll(-scrollOffset);
        scrollOffset = 0;
      }
    } else {
      // 非滚动模式：绘制进度条覆盖层
      final bottom = progress.toDouble();
      final width = size.width;

      // 对应原项目 Line 109: canvasRecorder.recordIfNeeded(readView.nextPage)
      if (canvasRecorder.needRecord() && !_isRecording) {
        _recordNextPage();
      } else if (!canvasRecorder.needRecord()) {
        // 对应原项目 Line 110-112: canvas.withClip + canvasRecorder.draw
        canvas.save();
        canvas.clipRect(Rect.fromLTRB(0, 0, width, bottom));
        canvasRecorder.draw(canvas);
        canvas.restore();
      }

      // 绘制进度线（对应原项目 Line 114-120）
      canvas.drawRect(Rect.fromLTRB(0, bottom - 1, width, bottom), _paint);

      // 对应原项目 Line 121: if (!isPausing) readView.postInvalidate()
      // 当 AnimationController 驱动时，不需要手动 invalidate（控制器已通过 listener 驱动重绘）
      // 仅在无 AnimationController 的回退模式下手动 invalidate
      if (!_isPausing && _progressController == null) {
        readView.invalidate();
      }
    }
  }

  /// 计算偏移量（对应原项目 Line 126-153）
  ///
  /// 在滚动模式下由外部调用以更新滚动偏移；
  /// 在非滚动模式且无 AnimationController 时，也用于更新进度。
  void computeOffset() {
    if (!isRunning || _isPausing || _isEInkMode) return;

    final currentTime = DateTime.now().millisecondsSinceEpoch;
    final elapsedTime = currentTime - lastTimeMillis;
    lastTimeMillis = currentTime;

    final readTime =
        ReadBookConfig.instance.autoReadSpeed * 1000.0; // 对应原项目 Line 135
    // _ReadViewState 没有 `height`：可用的高度属性是 pageContentHeight
    // （正文区高度，已排除状态栏/导航栏/页眉/页脚），正是自动翻页滚动的量。
    final height = readView.pageContentHeight;

    scrollOffsetRemain += height / readTime * elapsedTime;

    if (scrollOffsetRemain < 1) return;

    scrollOffset = scrollOffsetRemain.toInt();
    scrollOffsetRemain -= scrollOffset;

    if (readView.isScroll) {
      // 滚动模式：偏移量在 onDraw 中应用
    } else {
      // 非滚动模式：仅在无 AnimationController 时手动更新进度
      if (_progressController == null) {
        progress += scrollOffset;
        if (progress >= height) {
          if (!readView.fillPage(PageDirection.next)) {
            stop();
          } else {
            reset();
          }
        }
      }
    }
  }

  /// 运行（对应原项目 Line 155-165）- E-Ink 翻页回调
  void run() {
    if (!isRunning || _isPausing) return;

    if (!readView.fillPage(PageDirection.next)) {
      // 跨章加载中不能误停：还有下一章时保留倒计时重试，仅真书末停止
      if (readView.hasNextChapter() && _crossChapterRetries < 3) {
        _crossChapterRetries++;
        _scheduleEInkPageTurn();
        return;
      }
      stop();
    } else {
      if (_isEInkMode) {
        _scheduleEInkPageTurn(); // 对应原项目 Line 163
      }
    }
  }

  /// 释放资源
  void dispose() {
    _stopCountdownTicker();
    _eInkTimer?.cancel();
    _eInkTimer = null;
    _disposeProgressController();
    canvasRecorder.recycle();
  }

  // ===== 私有方法 =====

  /// 确保 vsync 可用（尝试从 readView 获取）
  void _ensureVsync() {
    if (_vsync == null && readView is TickerProvider) {
      _vsync = readView as TickerProvider;
    }
  }

  /// 启动进度条动画
  void _startProgressAnimation() {
    _disposeProgressController();
    if (_vsync == null) return;

    final speed = ReadBookConfig.instance.autoReadSpeed;
    _progressController =
        AnimationController(
            vsync: _vsync!,
            duration: Duration(seconds: speed),
          )
          ..addListener(_onProgressTick)
          ..addStatusListener(_onProgressStatus);

    _progressController!.forward();
  }

  /// 重新启动进度条动画（翻页后调用）
  void _restartProgressAnimation() {
    _disposeProgressController();
    if (_vsync == null) return;

    final speed = ReadBookConfig.instance.autoReadSpeed;
    _progressController =
        AnimationController(
            vsync: _vsync!,
            duration: Duration(seconds: speed),
          )
          ..addListener(_onProgressTick)
          ..addStatusListener(_onProgressStatus);

    _progressController!.forward();
  }

  /// 进度条动画每帧回调 - 更新 progress 值并触发重绘
  void _onProgressTick() {
    final height = readView.pageContentHeight;
    progress = (_progressController!.value * height).round();
    readView.invalidate();
  }

  /// 进度条动画状态回调 - 动画完成时执行翻页
  void _onProgressStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      // 进度条到达底部，执行翻页
      if (!readView.fillPage(PageDirection.next)) {
        stop();
      } else {
        reset();
      }
    }
  }

  void _syncCountdown() {
    countdownListener?.call(_elapsedSeconds, _totalSeconds);
  }

  void _startCountdownTicker() {
    if (!isRunning || _isPausing || !_showCountdown) return;
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!isRunning || _isPausing) return;
      if (_elapsedSeconds < _totalSeconds) {
        _elapsedSeconds++;
        _syncCountdown();
        readView.invalidate();
      }
    });
  }

  void _stopCountdownTicker() {
    _countdownTimer?.cancel();
    _countdownTimer = null;
  }

  /// 调度 E-Ink 翻页（对应原项目 readView.postDelayed）
  void _scheduleEInkPageTurn() {
    _eInkTimer?.cancel();
    final speed = ReadBookConfig.instance.autoReadSpeed;
    _eInkTimer = Timer(Duration(seconds: speed), run);
  }

  /// 释放进度条动画控制器
  void _disposeProgressController() {
    if (_progressController != null) {
      _progressController!.removeListener(_onProgressTick);
      _progressController!.removeStatusListener(_onProgressStatus);
      _progressController!.dispose();
      _progressController = null;
    }
  }

  /// 异步录制 nextPage（Flutter 平台适配）
  ///
  /// 对应原项目 Line 109: canvasRecorder.recordIfNeeded(readView.nextPage)
  /// 由于 Flutter Widget 渲染是异步的，需要使用 RepaintBoundary + toImage()
  void _recordNextPage() {
    if (_isRecording) return; // 避免重复录制

    final nextPage = readView.nextPage;
    if (nextPage == null) return;

    _isRecording = true;

    // 调用 PageViewState.screenshot 异步录制（发起后不管，故显式 unawaited）
    unawaited(
      nextPage
          .screenshot(canvasRecorder)
          .then((_) {
            _isRecording = false;
            // 录制完成后触发重绘
            if (isRunning && !_isPausing && !_isEInkMode) {
              readView.invalidate();
            }
          })
          .catchError((e) {
            _isRecording = false;
            debugPrint('CanvasRecorder record error: $e');
          }),
    );
  }
}
