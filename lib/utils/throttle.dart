/// 节流工具类
///
/// 对应原 Android 项目: io/legado/app/utils/Throttle.kt
///
/// Throttle 继承自 Debounce，在一段时间内限制函数调用频率。
/// 与 Debounce（防抖，只执行最后一次）不同，Throttle（节流）保证在指定时间间隔内
/// 至少执行一次，且首次调用立即执行（leading=true）。
library;

import 'dart:async';

/// 节流工具类 - 对应原 Android 项目的 `Throttle<T>`
///
/// Throttle 是 Debounce 的子类，默认 leading=true, trailing=true,
/// 即首次调用立即执行，最后一次调用在等待时间结束后也会执行。
///
/// [wait] 等待时间（毫秒）
/// [leading] 是否在等待周期开始时立即执行
/// [trailing] 是否在等待周期结束时执行最后一次调用
/// [func] 要节流执行的函数
class Throttle<T> {
  final int wait;
  final bool leading;
  final bool trailing;
  final T Function() func;

  Timer? _timer;
  DateTime? _lastCallTime;
  DateTime? _lastInvokeTime;
  T? _result;
  bool _hasTimer = false;

  Throttle({
    this.wait = 0,
    this.leading = true,
    this.trailing = true,
    required this.func,
  });

  /// 执行节流函数
  T? call() {
    final now = DateTime.now();
    _lastCallTime = now;

    final shouldInvoke = _shouldInvoke(now);

    if (shouldInvoke) {
      if (!_hasTimer) {
        return _leadingEdge(now);
      }
    }

    if (!_hasTimer) {
      _startTimer(wait);
    }

    return _result;
  }

  /// 取消 pending 的调用
  void cancel() {
    _timer?.cancel();
    _timer = null;
    _lastInvokeTime = null;
    _lastCallTime = null;
    _hasTimer = false;
  }

  /// 立即执行 pending 的调用
  T? flush() {
    if (_hasTimer) {
      return _trailingEdge(DateTime.now());
    }
    return _result;
  }

  /// 是否有 pending 的调用
  bool get pending => _hasTimer;

  T _invokeFunc(DateTime time) {
    _lastInvokeTime = time;
    _result = func();
    return _result as T;
  }

  void _startTimer(int milliseconds) {
    _hasTimer = true;
    _timer?.cancel();
    _timer = Timer(Duration(milliseconds: milliseconds), _timerExpired);
  }

  T? _leadingEdge(DateTime time) {
    _lastInvokeTime = time;
    _startTimer(wait);
    return leading ? _invokeFunc(time) : _result;
  }

  T? _trailingEdge(DateTime time) {
    _hasTimer = false;
    _timer?.cancel();
    _timer = null;
    return trailing ? _invokeFunc(time) : _result;
  }

  void _timerExpired() {
    final now = DateTime.now();
    if (_shouldInvoke(now)) {
      _trailingEdge(now);
    } else {
      _startTimer(_remainingWait(now));
    }
  }

  bool _shouldInvoke(DateTime time) {
    if (_lastCallTime == null) return true;

    final timeSinceLastCall = time.difference(_lastCallTime!).inMilliseconds;
    final timeSinceLastInvoke = _lastInvokeTime != null
        ? time.difference(_lastInvokeTime!).inMilliseconds
        : 0;

    return timeSinceLastCall >= wait ||
        timeSinceLastCall < 0 ||
        timeSinceLastInvoke >= wait;
  }

  int _remainingWait(DateTime time) {
    if (_lastCallTime == null) return wait;

    final timeSinceLastCall = time.difference(_lastCallTime!).inMilliseconds;
    final timeWaiting = wait - timeSinceLastCall;

    return timeWaiting;
  }
}

/// 便捷函数：创建节流
///
/// 对应原项目的 throttle() 顶层函数
Throttle<T> throttle<T>({
  int wait = 0,
  bool leading = true,
  bool trailing = true,
  required T Function() func,
}) {
  return Throttle<T>(
    wait: wait,
    leading: leading,
    trailing: trailing,
    func: func,
  );
}
