/// 视频播放配置 - 对应原项目 model/VideoPlay.kt 里的偏好部分
///
/// 上游用一个独立的 SharedPreferences 文件 `video_config` 存这 5 项；
/// Flutter 端没有多文件偏好，统一走 [AppConfig.instance.prefs]，
/// **key 与默认值保持与上游逐字一致**（便于将来同步/迁移）：
///
/// | key | 默认 | 上游含义 |
/// |---|---|---|
/// | `autoPlay` | `true` | 打开视频章节后自动播放 |
/// | `startFull` | `false` | 自动播放时直接进全屏（需先开 autoPlay） |
/// | `defaultFloatWindow` | `false` | 默认小窗（悬浮窗）播放 |
/// | `fullBottomProgressBar` | `true` | 全屏时在底部显示进度条 |
/// | `longPressSpeed` | `30` | 长按倍速，单位 0.1x（30 = 3.0x），范围 5..60 |
library;

import 'dart:async';

import 'app_config.dart';

/// 视频播放偏好（对应上游 `VideoPlay` 的静态属性）
class VideoPlayConfig {
  VideoPlayConfig._();

  static final VideoPlayConfig instance = VideoPlayConfig._();

  // 与上游一致的 key
  static const String keyAutoPlay = 'autoPlay';
  static const String keyStartFull = 'startFull';
  static const String keyDefaultFloatWindow = 'defaultFloatWindow';
  static const String keyFullBottomProgressBar = 'fullBottomProgressBar';
  static const String keyLongPressSpeed = 'longPressSpeed';

  /// 长按倍速的取值范围与默认值（对应上游 NumberPickerDialog 的 5..60 / 30）
  static const int minLongPressSpeed = 5;
  static const int maxLongPressSpeed = 60;
  static const int defaultLongPressSpeed = 30;

  /// 是否自动播放
  bool get autoPlay => AppConfig.instance.prefs.getBool(keyAutoPlay) ?? true;
  set autoPlay(bool value) {
    unawaited(AppConfig.instance.prefs.setBool(keyAutoPlay, value));
  }

  /// 自动播放时是否直接全屏（上游：需先启用自动播放才有意义）
  bool get startFull =>
      AppConfig.instance.prefs.getBool(keyStartFull) ?? false;
  set startFull(bool value) {
    unawaited(AppConfig.instance.prefs.setBool(keyStartFull, value));
  }

  /// 默认使用悬浮窗播放
  bool get defaultFloatWindow =>
      AppConfig.instance.prefs.getBool(keyDefaultFloatWindow) ?? false;
  set defaultFloatWindow(bool value) {
    unawaited(AppConfig.instance.prefs.setBool(keyDefaultFloatWindow, value));
  }

  /// 全屏时显示底部进度条
  bool get fullBottomProgressBar =>
      AppConfig.instance.prefs.getBool(keyFullBottomProgressBar) ?? true;
  set fullBottomProgressBar(bool value) {
    unawaited(
      AppConfig.instance.prefs.setBool(keyFullBottomProgressBar, value),
    );
  }

  /// 长按倍速（0.1x 为单位，30 = 3.0x）
  int get longPressSpeed {
    final value =
        AppConfig.instance.prefs.getInt(keyLongPressSpeed) ??
        defaultLongPressSpeed;
    return value.clamp(minLongPressSpeed, maxLongPressSpeed);
  }

  set longPressSpeed(int value) {
    unawaited(
      AppConfig.instance.prefs.setInt(
        keyLongPressSpeed,
        value.clamp(minLongPressSpeed, maxLongPressSpeed),
      ),
    );
  }

  /// 长按倍速的浮点值（如 3.0）
  double get longPressSpeedValue => longPressSpeed / 10.0;

  // ==================== 以下为本端扩展（上游不可配） ====================

  static const String keyGesturesEnabled = 'videoGesturesEnabled';
  static const String keySeekStepMs = 'videoSeekStepMs';

  /// 手势总开关：关掉后双击/长按/左右滑/上下滑都不响应，只保留点按控制条
  ///
  /// 用户要求新增；上游没有这一项。默认开，保持既有手感。
  bool get gesturesEnabled =>
      AppConfig.instance.prefs.getBool(keyGesturesEnabled) ?? true;
  set gesturesEnabled(bool value) {
    unawaited(AppConfig.instance.prefs.setBool(keyGesturesEnabled, value));
  }

  /// 双击/滑动之外的「快进/快退」步长档位（毫秒）
  ///
  /// 默认 500ms，范围 100..5000。左右滑手势本身仍按位移比例连续 seek
  /// （与上游一致），这个步长用于未来的按钮式快进/快退与键盘左右键。
  static const int minSeekStepMs = 100;
  static const int maxSeekStepMs = 5000;
  static const int defaultSeekStepMs = 500;

  int get seekStepMs {
    final value =
        AppConfig.instance.prefs.getInt(keySeekStepMs) ?? defaultSeekStepMs;
    return value.clamp(minSeekStepMs, maxSeekStepMs);
  }

  set seekStepMs(int value) {
    unawaited(
      AppConfig.instance.prefs.setInt(
        keySeekStepMs,
        value.clamp(minSeekStepMs, maxSeekStepMs),
      ),
    );
  }
}
