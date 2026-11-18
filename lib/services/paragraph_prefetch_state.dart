/// 段落朗读下一章预取的状态机（对应上游 ParagraphPrefetchState.kt）
///
/// 上游设计要点：**一次事件只尝试一次，等待期间不排定时器、不重试**。
/// `arm(key)` 换目标时重置；`claimAttempt` / `claimLoad` 用一次性令牌
/// 防止同一目标被重复触发；`clear()` 在取消朗读时彻底复位。
///
/// 本端用它消除「每次重建播放列表都重新预取下一章」的重复劳动。
class ParagraphPrefetchState<K> {
  ParagraphPrefetchState();

  K? _target;
  bool _attempted = false;
  bool _loading = false;

  /// 换目标时复位；同一目标重复 arm 不改状态
  void arm(K key) {
    if (_target == key) return;
    _target = key;
    _attempted = false;
    _loading = false;
  }

  /// 领取一次「开始预取」机会
  bool claimAttempt(K key) {
    if (_target != key || _attempted) return false;
    _attempted = true;
    return true;
  }

  /// 领取一次「加载下一章」机会（与 attempt 独立，但都要求尚未 attempt）
  bool claimLoad(K key) {
    if (_target != key || _attempted || _loading) return false;
    _loading = true;
    return true;
  }

  bool isPending(K key) => _target == key && !_attempted;

  void clear() {
    _target = null;
    _attempted = false;
    _loading = false;
  }
}
