import 'package:flutter_test/flutter_test.dart';

import 'package:legava/constants/event_bus.dart';

void main() {
  group('EventBus', () {
    test('postEvent 后监听者能收到数据', () async {
      final received = <dynamic>[];

      final cancel = observeEvent('test_event_1', received.add);
      postEvent('test_event_1', 'payload');
      await Future<void>.delayed(Duration.zero);

      expect(received, ['payload']);
      cancel();
    });

    test('多个监听者都能收到同一事件', () async {
      final a = <dynamic>[];
      final b = <dynamic>[];

      final cancelA = observeEvent('test_event_2', a.add);
      final cancelB = observeEvent('test_event_2', b.add);
      postEvent('test_event_2', 42);
      await Future<void>.delayed(Duration.zero);

      expect(a, [42]);
      expect(b, [42]);

      cancelA();
      cancelB();
    });

    test('取消订阅后不再接收', () async {
      final received = <dynamic>[];

      final cancel = observeEvent('test_event_3', received.add);
      cancel();

      postEvent('test_event_3', 'ignored');
      await Future<void>.delayed(Duration.zero);

      expect(received, isEmpty);
    });

    test('不同事件互不干扰', () async {
      final received = <dynamic>[];

      final cancel = observeEvent('test_event_a', received.add);
      postEvent('test_event_b', 'other');
      await Future<void>.delayed(Duration.zero);

      expect(received, isEmpty, reason: '未订阅的事件不应触发回调');
      cancel();
    });

    test('postEvent 可不带数据', () async {
      dynamic received = 'unset';

      final cancel = observeEvent('test_event_4', (data) => received = data);
      postEvent('test_event_4');
      await Future<void>.delayed(Duration.zero);

      expect(received, isNull);
      cancel();
    });
  });
}
