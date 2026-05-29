import 'dart:async';

/// 防抖工具类 - 对应原 Android 项目的 Debounce.kt
/// 
/// 防抖（Debounce）：在一段时间内只执行最后一次调用
/// 适用于搜索框输入、窗口resize等场景
class Debounce {
  Timer? _timer;

  /// 防抖执行
  /// 
  /// [delay] 延迟时间（毫秒）
  /// [action] 要执行的回调
  void call(int delay, VoidCallback action) {
    _timer?.cancel();
    _timer = Timer(Duration(milliseconds: delay), action);
  }

  /// 取消 pending 的调用
  void cancel() {
    _timer?.cancel();
    _timer = null;
  }

  /// 是否正在等待执行
  bool get isPending => _timer?.isActive ?? false;
}

/// 节流工具类
/// 
/// 节流（Throttle）：在一段时间内只执行第一次调用
/// 适用于滚动事件、按钮点击等场景
class Throttle {
  DateTime? _lastExecution;
  final int _interval;

  Throttle({int interval = 300}) : _interval = interval;

  /// 节流执行
  /// 
  /// 返回 true 表示可以执行，false 表示被节流
  bool call(VoidCallback action) {
    final now = DateTime.now();
    
    if (_lastExecution == null || 
        now.difference(_lastExecution!).inMilliseconds >= _interval) {
      _lastExecution = now;
      action();
      return true;
    }
    
    return false;
  }

  /// 重置节流状态
  void reset() {
    _lastExecution = null;
  }
}

/// 异步防抖工具类
class AsyncDebounce {
  Timer? _timer;
  Completer? _completer;

  /// 异步防抖执行
  /// 
  /// 返回 Future，在所有防抖完成后完成
  Future<T?> call<T>(int delay, Future<T> Function() action) {
    _timer?.cancel();
    _completer?.completeError(StateError('Cancelled by new call'));
    
    final completer = Completer<T?>();
    _completer = completer;
    _timer = Timer(Duration(milliseconds: delay), () async {
      try {
        final result = await action();
        if (!completer.isCompleted) {
          completer.complete(result);
        }
      } catch (e, stackTrace) {
        if (!completer.isCompleted) {
          completer.completeError(e, stackTrace);
        }
      }
    });
    
    return completer.future;
  }

  /// 取消 pending 的调用
  void cancel() {
    _timer?.cancel();
    _completer?.completeError(StateError('Cancelled'));
    _timer = null;
    _completer = null;
  }
}

/// 支持前缘/后缘触发的防抖工具类 - 对应原 Android 项目的 Debounce.kt
///
/// 前缘触发（leading）：首次调用时立即执行
/// 后缘触发（trailing）：等待时间结束后执行最后一次调用
/// 适用于按键翻页防抖、鼠标滚轮防抖等场景
class LeadingTrailingDebounce {
  Timer? _timer;
  bool _leadingExecuted = false;
  VoidCallback? _pendingAction;

  int wait;
  bool leading;
  bool trailing;

  LeadingTrailingDebounce({
    this.wait = 600,
    this.leading = true,
    this.trailing = false,
  });

  void call(VoidCallback action) {
    _pendingAction = action;

    if (leading && !_leadingExecuted) {
      _leadingExecuted = true;
      action();
    }

    _timer?.cancel();
    _timer = Timer(Duration(milliseconds: wait), () {
      _leadingExecuted = false;
      if (trailing && _pendingAction != null) {
        _pendingAction!();
      }
      _pendingAction = null;
    });
  }

  void cancel() {
    _timer?.cancel();
    _timer = null;
    _leadingExecuted = false;
    _pendingAction = null;
  }

  void dispose() {
    cancel();
  }
}

/// 函数扩展 - 便捷使用防抖和节流
extension DebounceExtension on VoidCallback {
  /// 创建防抖函数
  Debounce debounce() => Debounce();
  
  /// 创建节流函数
  Throttle throttle({int interval = 300}) => Throttle(interval: interval);
}

typedef VoidCallback = void Function();
