/// 书源校验事件中心
///
/// 对应上游带 sessionId 的 EventBus：进度与完成事件按会话分发，
/// 页面重建、Web API、MCP 可以同时监听而不互相覆盖。
library;

class CheckSourceEventHub {
  CheckSourceEventHub._();

  static final Map<Object, CheckSourceEventListener> _listeners =
      <Object, CheckSourceEventListener>{};

  static void addListener(
    Object owner, {
    void Function(String message, int current, int total)? onProgress,
    void Function()? onComplete,
    int? sessionId,
  }) {
    _listeners[owner] = CheckSourceEventListener(
      onProgress: onProgress,
      onComplete: onComplete,
      sessionId: sessionId,
    );
  }

  static void removeListener(Object owner) => _listeners.remove(owner);

  static void emitProgress(
    String message,
    int current,
    int total, {
    required int? sessionId,
  }) {
    for (final listener in _listeners.values.toList(growable: false)) {
      if (!_owns(listener, sessionId)) continue;
      listener.onProgress?.call(message, current, total);
    }
  }

  static void emitComplete({required int? sessionId}) {
    for (final listener in _listeners.values.toList(growable: false)) {
      if (!_owns(listener, sessionId)) continue;
      listener.onComplete?.call();
    }
  }

  static bool _owns(CheckSourceEventListener listener, int? sessionId) {
    if (listener.sessionId == null || sessionId == null) return true;
    return listener.sessionId == sessionId;
  }
}

class CheckSourceEventListener {
  const CheckSourceEventListener({
    this.onProgress,
    this.onComplete,
    this.sessionId,
  });

  final void Function(String message, int current, int total)? onProgress;
  final void Function()? onComplete;
  final int? sessionId;
}
