import 'package:flutter_test/flutter_test.dart';

import 'package:legava_flutter/utils/event_bus_extensions.dart';

void main() {
  group('EventBus', () {
    test('emit 后监听者能收到数据', () async {
      final bus = EventBus();
      final received = <dynamic>[];

      final sub = bus.listen('test_event_1', received.add);
      bus.emit('test_event_1', 'payload');
      await Future<void>.delayed(Duration.zero);

      expect(received, ['payload']);
      await sub.cancel();
    });

    test('多个监听者都能收到同一事件', () async {
      final bus = EventBus();
      final a = <dynamic>[];
      final b = <dynamic>[];

      final subA = bus.listen('test_event_2', a.add);
      final subB = bus.listen('test_event_2', b.add);
      bus.emit('test_event_2', 42);
      await Future<void>.delayed(Duration.zero);

      expect(a, [42]);
      expect(b, [42]);

      await subA.cancel();
      await subB.cancel();
    });

    test('取消订阅后不再接收', () async {
      final bus = EventBus();
      final received = <dynamic>[];

      final sub = bus.listen('test_event_3', received.add);
      await sub.cancel();

      bus.emit('test_event_3', 'ignored');
      await Future<void>.delayed(Duration.zero);

      expect(received, isEmpty);
    });

    test('不同事件互不干扰', () async {
      final bus = EventBus();
      final received = <dynamic>[];

      final sub = bus.listen('test_event_a', received.add);
      bus.emit('test_event_b', 'other');
      await Future<void>.delayed(Duration.zero);

      expect(received, isEmpty, reason: '未订阅的事件不应触发回调');
      await sub.cancel();
    });

    test('emit 可不带数据', () async {
      final bus = EventBus();
      dynamic received = 'unset';

      final sub = bus.listen('test_event_4', (data) => received = data);
      bus.emit('test_event_4');
      await Future<void>.delayed(Duration.zero);

      expect(received, isNull);
      await sub.cancel();
    });
  });
}
