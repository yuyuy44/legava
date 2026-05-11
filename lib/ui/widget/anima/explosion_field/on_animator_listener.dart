/// 爆炸动画监听器 - 对应原项目的 OnAnimatorListener.kt
///
/// 功能：动画生命周期回调
library;

/// 爆炸动画监听器
abstract class OnAnimatorListener {
  /// 动画开始
  void onAnimationStart();

  /// 动画结束
  void onAnimationEnd();

  /// 动画取消
  void onAnimationCancel();
}
