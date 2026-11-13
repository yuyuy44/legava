import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// Canvas 录制器 - 对应原项目 CanvasRecorder.kt
///
/// 用于缓存绘制结果，避免重复绘制，提升性能
class CanvasRecorder {
  ui.Picture? _picture;
  ui.Size _size = ui.Size.zero;
  bool _isDirty = true;

  /// 宽度
  int get width => _size.width.toInt();

  /// 高度
  int get height => _size.height.toInt();

  /// 开始录制（对应原项目 Line 11）
  Canvas beginRecording(int width, int height) {
    _size = ui.Size(width.toDouble(), height.toDouble());
    final recorder = ui.PictureRecorder();
    return Canvas(recorder);
  }

  /// 结束录制（对应原项目 Line 13）
  void endRecording() {
    // PictureRecorder 在 Flutter 中不需要显式结束
  }

  /// 绘制到目标 Canvas（对应原项目 Line 15）
  void draw(Canvas canvas) {
    if (_picture != null) {
      canvas.drawPicture(_picture!);
    }
  }

  /// 标记为脏（需要重新录制）（对应原项目 Line 17）
  void invalidate() {
    _isDirty = true;
  }

  /// 回收资源（对应原项目 Line 19）
  void recycle() {
    _picture?.dispose();
    _picture = null;
    _isDirty = true;
  }

  /// 是否为脏状态（对应原项目 Line 21）
  bool isDirty() => _isDirty;

  /// 是否被锁定（对应原项目 Line 23）
  ///
  /// 原项目 CanvasRecorderLocked 使用 ReentrantLock 实现线程安全锁。
  /// Flutter 单 isolate 模型下 UI 渲染无并发访问问题，无需锁机制，
  /// 因此始终返回 false（与原项目 BaseCanvasRecorder 行为一致）。
  bool isLocked() => false;

  /// 是否需要录制（对应原项目 Line 25 + BaseCanvasRecorder Line 33）
  ///
  /// 对齐原项目: isDirty() && !isLocked()
  bool needRecord() => isDirty() && !isLocked();

  /// 录制绘制内容（对应原项目 CanvasRecorderExtensions.kt Line 25-34）
  void record(int width, int height, void Function(Canvas) block) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    _size = ui.Size(width.toDouble(), height.toDouble());

    try {
      block(canvas);
      _picture = recorder.endRecording();
      _isDirty = false;
    } finally {
      endRecording();
    }
  }

  /// 如果需要则录制（对应原项目 CanvasRecorderExtensions.kt Line 17-23）
  bool recordIfNeeded(void Function(Canvas) block) {
    if (!needRecord()) return false;
    record(width, height, block);
    return true;
  }

  /// 如果需要则录制并绘制（对应原项目 CanvasRecorderExtensions.kt Line 36-44）
  ///
  /// 先按需录制到 Picture 缓存，再将缓存绘制到目标 canvas
  void recordIfNeededThenDraw(
    Canvas canvas,
    int width,
    int height,
    void Function(Canvas) block,
  ) {
    if (needRecord()) {
      record(width, height, block);
    }
    draw(canvas);
  }
}
