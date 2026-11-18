import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 书源 java.reLoginView() 从「只 post 无监听」补齐为全局登录弹窗
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('App 根节点监听 reLoginView 并弹 SourceLoginV2Dialog', () {
    final app = read('lib/legava_app.dart');
    expect(app.contains('observeEvent(EventBus.reLoginView'), isTrue);
    expect(app.contains('SourceLoginV2Dialog('), isTrue);
    expect(app.contains('appNavigatorKey.currentContext'), isTrue);
    expect(app.contains("sourceType: 'bookSource'"), isTrue);
    // 生命周期：dispose 时必须取消订阅
    expect(app.contains('_reLoginSubscription?.call()'), isTrue);
  });

  test('桥层仍按上游语义 post 事件（带 sourceKey / deltaUp）', () {
    final bridge = read('lib/helpers/js_bridge.dart');
    expect(bridge.contains("postEvent(EventBus.reLoginView, {"), isTrue);
    expect(bridge.contains("'sourceKey':"), isTrue);
    expect(bridge.contains("'deltaUp':"), isTrue);
  });

  test('事件常量存在且注释标明上游语义', () {
    final bus = read('lib/constants/event_bus.dart');
    expect(bus.contains("reLoginView = 'reLoginView'"), isTrue);
    expect(bus.contains('java.reLoginView'), isTrue);
  });
}
