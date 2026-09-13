import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:legava_flutter/utils/debounce.dart';

void main() {
  group('Debounce', () {
    test('未触发时 isPending 为 false', () {
      expect(Debounce().isPending, isFalse);
    });

    test('延迟结束后才执行', () {
      fakeAsync((async) {
        var called = false;
        final debounce = Debounce();

        debounce.call(100, () => called = true);
        expect(called, isFalse, reason: '延迟未到不应执行');
        expect(debounce.isPending, isTrue);

        async.elapse(const Duration(milliseconds: 100));
        expect(called, isTrue);
      });
    });

    test('重复调用只执行最后一次', () {
      fakeAsync((async) {
        var last = 0;
        final debounce = Debounce();

        debounce.call(100, () => last = 1);
        debounce.call(100, () => last = 2);
        debounce.call(100, () => last = 3);

        async.elapse(const Duration(milliseconds: 100));

        expect(last, 3, reason: '防抖应只保留最后一次调用');
      });
    });

    test('cancel 后不再执行', () {
      fakeAsync((async) {
        var called = false;
        final debounce = Debounce();

        debounce.call(100, () => called = true);
        debounce.cancel();

        expect(debounce.isPending, isFalse);
        async.elapse(const Duration(milliseconds: 200));
        expect(called, isFalse);
      });
    });
  });

  group('Throttle', () {
    test('间隔内只执行第一次，后续被节流', () {
      var count = 0;
      final throttle = Throttle();

      expect(throttle.call(() => count++), isTrue);
      expect(throttle.call(() => count++), isFalse, reason: '间隔内应被节流');
      expect(throttle.call(() => count++), isFalse);

      expect(count, 1);
    });

    test('reset 之后重新放行', () {
      var count = 0;
      final throttle = Throttle();

      throttle.call(() => count++);
      expect(throttle.call(() => count++), isFalse);

      throttle.reset();
      expect(throttle.call(() => count++), isTrue, reason: 'reset 后应可再次执行');

      expect(count, 2);
    });
  });
}
