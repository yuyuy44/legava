/// 下拉切换书签的手势判定（对应原项目 ReadView.kt 的纯函数部分）
///
/// 抽出来是为了可测：阈值判定错了表现为"轻轻一拉就加书签"或"怎么拉都不触发"，
/// 靠真机试很难调准。
library;

/// 默认的触摸滑动阈值（dp）
///
/// 与阅读页的 `_defaultTouchSlop`（= 18，等价 kTouchSlop）一致。放在这里是为了
/// 让"默认触发距离 = touchSlop * 6"的提示文案与手势判定共用同一份，避免两处
/// 各写一个数字导致显示与行为漂移。
const double defaultPullBookmarkTouchSlop = 18.0;

/// 下拉手势的状态
enum PullBookmarkGestureState {
  /// 不是下拉（横向为主，或没超过阈值下限）
  none,

  /// 正在拉，但还没到触发距离
  pulling,

  /// 达到触发距离，松手即切换书签
  ready,
}

/// 判定下拉手势（对应原项目 classifyPullBookmarkGesture）
///
/// - [deltaY] 向下的位移（必须为正才是下拉）
/// - [deltaX] 横向位移；横向为主时不算下拉，避免与翻页冲突
/// - [touchSlop] 系统最小滑动距离
/// - [triggerDistance] 触发距离
PullBookmarkGestureState classifyPullBookmarkGesture({
  required double deltaX,
  required double deltaY,
  required double touchSlop,
  required double triggerDistance,
}) {
  if (deltaY <= touchSlop || deltaY <= deltaX.abs()) {
    return PullBookmarkGestureState.none;
  }
  return deltaY >= triggerDistance
      ? PullBookmarkGestureState.ready
      : PullBookmarkGestureState.pulling;
}

/// 触发距离（对应原项目 resolvePullBookmarkDistance）
///
/// 配置为 0 时用默认值 `touchSlop * 6`。
double resolvePullBookmarkDistance(double configuredDistance, double touchSlop) =>
    configuredDistance > 0 ? configuredDistance : touchSlop * 6;

/// 下拉时页面跟随下移的偏移（对应原项目 resolvePullBookmarkPageOffset）
///
/// 位移的一半，且不超过视口高度的 35% —— 拉太多页面会跑出屏幕。
double resolvePullBookmarkPageOffset(double deltaY, double viewHeight) {
  final value = deltaY * 0.5;
  final max = (viewHeight < 0 ? 0 : viewHeight) * 0.35;
  if (value < 0) return 0;
  return value > max ? max : value;
}
