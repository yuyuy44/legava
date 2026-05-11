/// SeekBar 变化监听器 - 对应原项目的 SeekBarChangeListener.kt (19行)
///
/// 功能：
/// - 监听 SeekBar 进度变化
/// - 监听触摸开始/结束事件
library;

/// SeekBar 变化监听器接口（对齐原项目 Line 5-19）
abstract class SeekBarChangeListener {
  /// 进度改变回调（对齐原项目 Line 7-9）
  void onProgressChanged(double progress, bool fromUser) {}

  /// 开始触摸回调（对齐原项目 Line 11-13）
  void onStartTrackingTouch() {}

  /// 停止触摸回调（对齐原项目 Line 15-17）
  void onStopTrackingTouch() {}
}
