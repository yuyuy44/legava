/// 事件总线 - 对应原 Android 项目的 LiveEventBus
///
/// 用于应用内组件间通信的轻量级事件总线
/// 基于 Dart StreamController 实现
library;

import 'dart:async';

/// 事件总线
class EventBus {
  static final EventBus _instance = EventBus._internal();
  factory EventBus() => _instance;
  EventBus._internal();

  /// 事件流控制器映射表
  final Map<String, StreamController<dynamic>> _controllers = {};

  /// 订阅者映射表（用于自动清理）
  final Map<String, List<StreamSubscription>> _subscriptions = {};

  /// 发送事件
  ///
  /// [event] 事件名称（对应原项目的 EventBus 常量）
  /// [data] 事件数据（可选）
  void emit(String event, [dynamic data]) {
    if (!_controllers.containsKey(event)) {
      _controllers[event] = StreamController<dynamic>.broadcast();
    }

    _controllers[event]!.add(data);
  }

  /// 监听事件
  ///
  /// [event] 事件名称
  /// [onData] 事件回调
  /// [cancelOnError] 出错时是否取消订阅
  /// 返回：订阅对象（可用于手动取消）
  StreamSubscription listen(
    String event,
    void Function(dynamic data) onData, {
    bool cancelOnError = false,
  }) {
    if (!_controllers.containsKey(event)) {
      _controllers[event] = StreamController<dynamic>.broadcast();
    }

    final subscription = _controllers[event]!.stream.listen(
      onData,
      cancelOnError: cancelOnError,
    );

    // 记录订阅者（用于自动清理）
    if (!_subscriptions.containsKey(event)) {
      _subscriptions[event] = [];
    }
    _subscriptions[event]!.add(subscription);

    return subscription;
  }

  /// 监听事件（一次性）
  ///
  /// [event] 事件名称
  /// [onData] 事件回调
  void listenOnce(String event, void Function(dynamic data) onData) {
    if (!_controllers.containsKey(event)) {
      _controllers[event] = StreamController<dynamic>.broadcast();
    }

    StreamSubscription? subscription;
    subscription = _controllers[event]!.stream.listen((data) {
      onData(data);
      subscription?.cancel();
    });
  }

  /// 取消指定事件的所有订阅
  ///
  /// [event] 事件名称
  Future<void> cancel(String event) async {
    if (_subscriptions.containsKey(event)) {
      for (final subscription in _subscriptions[event]!) {
        await subscription.cancel();
      }
      _subscriptions[event]!.clear();
    }

    if (_controllers.containsKey(event)) {
      await _controllers[event]!.close();
      _controllers.remove(event);
    }
  }

  /// 取消所有订阅并关闭所有控制器
  Future<void> dispose() async {
    for (final subscriptions in _subscriptions.values) {
      for (final subscription in subscriptions) {
        await subscription.cancel();
      }
    }
    _subscriptions.clear();

    for (final controller in _controllers.values) {
      await controller.close();
    }
    _controllers.clear();
  }

  /// 获取指定事件的监听者数量
  int getListenerCount(String event) {
    return _subscriptions[event]?.length ?? 0;
  }

  /// 是否有指定事件的监听者
  bool hasListeners(String event) {
    return getListenerCount(event) > 0;
  }
}

/// 全局事件总线实例
final EventBus eventBus = EventBus();
