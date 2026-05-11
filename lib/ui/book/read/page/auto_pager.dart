import 'dart:async';
import 'package:flutter/material.dart';
import 'entities/page_direction.dart';
// 导入 ReadView 类型
import 'package:legado_flutter/helpers/config/app_config.dart'; // 导入 AppConfig
import 'package:legado_flutter/helpers/config/read_book_config.dart'; // 导入 ReadBookConfig
import 'package:legado_flutter/res/values/app_colors.dart'; // 导入 AppColors
import 'package:legado_flutter/utils/canvasrecorder/canvas_recorder.dart'; // 导入 CanvasRecorder

/// 自动翻页 - 对应原 Android 项目的 AutoPager.kt
///
/// 注意：这是一个简化版本，完整功能需要以下模块支持：
/// - ReadView（阅读视图）
/// - PageView（页面视图）
/// - ReadBookConfig.autoReadSpeed（自动阅读速度配置）
class AutoPager {
  final dynamic readView; // _ReadViewState 类型（由于是私有类，使用 dynamic）

  int progress = 0;
  bool isRunning = false;
  bool _isPausing = false;
  bool _isEInkMode = false;
  double scrollOffsetRemain = 0.0;
  int scrollOffset = 0;
  int lastTimeMillis = 0;

  Timer? _timer;
  final CanvasRecorder canvasRecorder = CanvasRecorder(); // 对应原项目 Line 26
  bool _isRecording = false; // 标记是否正在录制

  AutoPager(this.readView);

  /// 开始自动翻页（对应原项目 Line 30-41）
  void start() {
    if (isRunning) return;

    isRunning = true;
    _isEInkMode = AppConfig.instance.isEInkMode; // 对应原项目 Line 32

    // 禁用文本选择
    readView.curPage?.upSelectAble(false);

    if (_isEInkMode) {
      // E-Ink 模式：定时翻页
      final speed = ReadBookConfig.instance.autoReadSpeed; // 对应原项目 Line 35
      _timer = Timer.periodic(Duration(seconds: speed), (_) {
        run();
      });
    } else {
      // 普通模式：平滑滚动
      lastTimeMillis = DateTime.now().millisecondsSinceEpoch;

      // 异步录制 nextPage（对应原项目 Line 109）
      _recordNextPage();

      readView.invalidate();
    }
  }

  /// 停止自动翻页（对应原项目 Line 43-55）
  void stop() {
    if (!isRunning) return;

    isRunning = false;
    _isPausing = false;
    _isEInkMode = false;

    _timer?.cancel();
    _timer = null;

    // 恢复文本选择
    readView.curPage?.upSelectAble(
      AppConfig.instance.prefs.getBool('textSelectAble') ?? true,
    ); // 对应原项目 Line 51
    readView.invalidate();

    reset();
    canvasRecorder.recycle(); // 对应原项目 Line 54
  }

  /// 暂停自动翻页（对应原项目 Line 57-63）
  void pause() {
    if (!isRunning) return;

    _isPausing = true;
    _timer?.cancel();
    _timer = null;
  }

  /// 恢复自动翻页（对应原项目 Line 65-76）
  void resume() {
    if (!isRunning) return;

    _isPausing = false;

    if (_isEInkMode) {
      final speed = ReadBookConfig.instance.autoReadSpeed; // 对应原项目 Line 71
      _timer = Timer.periodic(Duration(seconds: speed), (_) {
        run();
      });
    } else {
      lastTimeMillis = DateTime.now().millisecondsSinceEpoch;
      readView.invalidate();
    }
  }

  /// 重置（对应原项目 Line 78-88）
  void reset() {
    if (_isEInkMode) {
      _timer?.cancel();
      final speed = ReadBookConfig.instance.autoReadSpeed; // 对应原项目 Line 81
      _timer = Timer.periodic(Duration(seconds: speed), (_) {
        run();
      });
    } else {
      progress = 0;
      scrollOffsetRemain = 0.0;
      scrollOffset = 0;
      canvasRecorder.invalidate(); // 对应原项目 Line 86

      // 重新录制 nextPage
      _recordNextPage();
    }
  }

  /// 更新录制器（对应原项目 Line 90-93）
  void upRecorder() {
    canvasRecorder.recycle(); // 对应原项目 Line 91
    // CanvasRecorder 会在下次 needRecord 时自动创建新的录制器
  }

  /// 绘制（对应原项目 Line 95-124）
  void onDraw(Canvas canvas, Size size) {
    if (!isRunning || _isEInkMode) return;

    if (readView.isScroll ?? false) {
      // 滚动模式
      if (!_isPausing) {
        readView.curPage?.scroll(-scrollOffset);
        scrollOffset = 0;
      }
    } else {
      // 非滚动模式：绘制进度条
      final bottom = progress.toDouble();
      final width = size.width;

      // 对应原项目 Line 109-112: canvasRecorder.recordIfNeeded + canvas.withClip
      // Flutter 实现：如果已录制 nextPage，则使用裁剪区域绘制
      if (canvasRecorder.needRecord() && !_isRecording) {
        // 录制器需要更新且未在录制中，触发异步录制
        _recordNextPage();
      } else if (!canvasRecorder.needRecord()) {
        // 已有录制结果，使用裁剪区域绘制（对应原项目 Line 110-112）
        canvas.save();
        canvas.clipRect(Rect.fromLTRB(0, 0, width, bottom));
        canvasRecorder.draw(canvas);
        canvas.restore();
      }

      // 绘制进度线（对应原项目 Line 114-120）
      final paint = Paint()
        ..color = AppColors
            .accent // 对应原项目 Line 37: ThemeStore.accentColor
        ..strokeWidth = 1.0;

      canvas.drawRect(Rect.fromLTRB(0, bottom - 1, width, bottom), paint);

      if (!_isPausing) {
        readView.invalidate(); // 对应原项目 Line 121: readView.postInvalidate()
      }
    }
  }

  /// 计算偏移量（对应原项目 Line 126-153）
  void computeOffset() {
    if (!isRunning || _isPausing || _isEInkMode) return;

    final currentTime = DateTime.now().millisecondsSinceEpoch;
    final elapsedTime = currentTime - lastTimeMillis;
    lastTimeMillis = currentTime;

    final readTime =
        ReadBookConfig.instance.autoReadSpeed * 1000.0; // 对应原项目 Line 135
    final height = readView.height ?? 0;

    scrollOffsetRemain += height / readTime * elapsedTime;

    if (scrollOffsetRemain < 1) return;

    scrollOffset = scrollOffsetRemain.toInt();
    scrollOffsetRemain -= scrollOffset;

    if (!(readView.isScroll ?? false)) {
      progress += scrollOffset;
      if (progress >= height) {
        // 填充下一页
        if (!readView.fillPage(PageDirection.next)) {
          stop();
        } else {
          reset();
        }
      }
    }
  }

  /// 运行（对应原项目 Line 155-165）
  void run() {
    if (!isRunning || _isPausing) return;

    // 填充下一页
    if (!readView.fillPage(PageDirection.next)) {
      stop();
    } else {
      if (_isEInkMode) {
        final speed = ReadBookConfig.instance.autoReadSpeed; // 对应原项目 Line 163
        _timer = Timer.periodic(Duration(seconds: speed), (_) {
          run();
        });
      }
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

    // 调用 PageViewState.screenshot 异步录制
    (nextPage as dynamic)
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
        });
  }
}
