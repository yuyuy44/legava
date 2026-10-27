/// 视频页的纯计算逻辑（手势映射 / 竖屏判定）
///
/// 抽出来是为了可单测：这些规则与原项目一致，但散在 State 里就无法覆盖。
///
/// | 规则 | 原项目 |
/// |---|---|
/// | 左半屏上下滑 = 亮度、右半屏 = 音量 | VideoPlayer 手势分区 |
/// | 竖屏视频全屏保持竖屏（`isPortraitVideo`） | model/VideoPlay.kt |
library;

import 'package:flutter/services.dart' show DeviceOrientation;

/// 手势数值映射
class VideoGestureMath {
  const VideoGestureMath._();

  /// 手势灵敏度：纵向滑动多少像素改变 100%
  static const double defaultSensitivity = 300;

  /// 按纵向位移调整一个 0~1 的取值（亮度 / 音量共用）
  ///
  /// 手指向上滑（[deltaY] < 0）→ 变大；向下滑 → 变小；结果钳制在 0~1。
  static double adjust(
    double current,
    double deltaY, {
    double sensitivity = defaultSensitivity,
  }) {
    if (sensitivity <= 0) return current.clamp(0.0, 1.0);
    return (current - deltaY / sensitivity).clamp(0.0, 1.0);
  }

  /// 展示用的百分比（0~100 整数）
  static int percent(double value) => (value.clamp(0.0, 1.0) * 100).round();
}

/// 画面方向相关
class VideoDisplay {
  const VideoDisplay._();

  /// 是否竖屏视频（对应上游 `VideoPlay.isPortraitVideo`）
  ///
  /// 宽高比 < 1 视为竖屏；未知（<=0）按横屏处理，避免全屏后卡在竖屏。
  static bool isPortrait(double aspectRatio) =>
      aspectRatio > 0 && aspectRatio < 1.0;

  /// 全屏时该用哪些方向
  ///
  /// 竖屏视频保持竖屏（否则两侧全是黑边），横屏视频才转横屏。
  static List<DeviceOrientation> fullscreenOrientations(double aspectRatio) {
    if (isPortrait(aspectRatio)) {
      return const [DeviceOrientation.portraitUp];
    }
    return const [
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ];
  }
}
