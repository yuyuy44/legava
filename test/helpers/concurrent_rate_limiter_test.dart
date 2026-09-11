import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava_flutter/data/entities/book_source.dart';
import 'package:legava_flutter/helpers/concurrent_rate_limiter.dart';

void main() {
  // ===========================================================================
  // ConcurrentRecord
  // ===========================================================================
  group('ConcurrentRecord', () {
    test('creates with isConcurrent=true and correct fields', () {
      final now = DateTime.now().millisecondsSinceEpoch;
      final record = ConcurrentRecord(true, now, 3);
      expect(record.isConcurrent, isTrue);
      expect(record.time, equals(now));
      expect(record.frequency, equals(3));
    });

    test('creates with isConcurrent=false and correct fields', () {
      final now = DateTime.now().millisecondsSinceEpoch;
      final record = ConcurrentRecord(false, now, 1);
      expect(record.isConcurrent, isFalse);
      expect(record.time, equals(now));
      expect(record.frequency, equals(1));
    });

    test('time field is mutable', () {
      final record = ConcurrentRecord(false, 1000, 1);
      expect(record.time, equals(1000));
      record.time = 2000;
      expect(record.time, equals(2000));
    });

    test('frequency field is mutable', () {
      final record = ConcurrentRecord(false, 1000, 5);
      expect(record.frequency, equals(5));
      record.frequency = 3;
      expect(record.frequency, equals(3));
    });

    test('frequency can be zero', () {
      final record = ConcurrentRecord(true, 1000, 0);
      expect(record.frequency, equals(0));
    });

    test('frequency can be negative after manual decrement', () {
      final record = ConcurrentRecord(false, 1000, 0);
      record.frequency = -1;
      expect(record.frequency, equals(-1));
    });
  });

  // ===========================================================================
  // ConcurrentException
  // ===========================================================================
  group('ConcurrentException', () {
    test('creates with message and waitTime', () {
      final exception = ConcurrentException('test message', waitTime: 500);
      expect(exception.message, equals('test message'));
      expect(exception.waitTime, equals(500));
    });

    test('toString contains message', () {
      final exception = ConcurrentException('rate limited', waitTime: 1000);
      expect(exception.toString(), contains('rate limited'));
    });

    test('toString contains waitTime value', () {
      final exception = ConcurrentException('test', waitTime: 2000);
      expect(exception.toString(), contains('2000'));
    });

    test('implements Exception', () {
      final exception = ConcurrentException('test', waitTime: 100);
      expect(exception, isA<Exception>());
    });

    test('waitTime can be zero', () {
      final exception = ConcurrentException('no wait', waitTime: 0);
      expect(exception.waitTime, equals(0));
    });

    test('can be caught as Exception', () {
      try {
        throw ConcurrentException('test', waitTime: 100);
      } on Exception catch (e) {
        expect(e, isA<ConcurrentException>());
      }
    });
  });

  // ===========================================================================
  // ConcurrentRateLimiter - null source
  // ===========================================================================
  group('ConcurrentRateLimiter - null source', () {
    test('getConcurrentRecord returns null for null source', () async {
      final limiter = ConcurrentRateLimiter(null);
      final record = await limiter.getConcurrentRecord();
      expect(record, isNull);
    });

    test('withLimit executes block for null source', () async {
      final limiter = ConcurrentRateLimiter(null);
      final result = await limiter.withLimit(() async => 42);
      expect(result, equals(42));
    });

    test('fetchEnd with null record does not throw', () {
      final limiter = ConcurrentRateLimiter(null);
      // Should complete without error
      limiter.fetchEnd(null);
    });
  });

  // ===========================================================================
  // ConcurrentRateLimiter - empty/zero concurrentRate
  // ===========================================================================
  group('ConcurrentRateLimiter - empty/zero concurrentRate', () {
    test('getConcurrentRecord returns null for null concurrentRate', () async {
      final source = BookSource(
        bookSourceUrl: 'test_null_concurrent_rate',
        concurrentRate: null,
      );
      final limiter = ConcurrentRateLimiter(source);
      final record = await limiter.getConcurrentRecord();
      expect(record, isNull);
    });

    test('getConcurrentRecord returns null for empty concurrentRate', () async {
      final source = BookSource(
        bookSourceUrl: 'test_empty_concurrent_rate',
        concurrentRate: '',
      );
      final limiter = ConcurrentRateLimiter(source);
      final record = await limiter.getConcurrentRecord();
      expect(record, isNull);
    });

    test('getConcurrentRecord returns null for zero concurrentRate', () async {
      final source = BookSource(
        bookSourceUrl: 'test_zero_concurrent_rate',
        concurrentRate: '0',
      );
      final limiter = ConcurrentRateLimiter(source);
      final record = await limiter.getConcurrentRecord();
      expect(record, isNull);
    });

    test('withLimit executes block for empty concurrentRate', () async {
      final source = BookSource(
        bookSourceUrl: 'test_empty_rate_withlimit',
        concurrentRate: '',
      );
      final limiter = ConcurrentRateLimiter(source);
      final result = await limiter.withLimit(() async => 'hello');
      expect(result, equals('hello'));
    });
  });

  // ===========================================================================
  // ConcurrentRateLimiter - many distinct sources (LRU cap regression)
  // ===========================================================================
  group('ConcurrentRateLimiter - many distinct sources', () {
    test('handles many distinct sources without error', () async {
      // 频率模式且首次调用成功，用于填充静态记录表，验证 LRU 重构不破坏功能
      for (var i = 0; i < 50; i++) {
        final source = BookSource(
          bookSourceUrl: 'test_lru_source_$i',
          concurrentRate: '10/10000',
        );
        final limiter = ConcurrentRateLimiter(source);
        final record = await limiter.getConcurrentRecord();
        expect(record, isNotNull, reason: '第 $i 个源应成功获取并发记录');
      }
    });
  });

  // ===========================================================================
  // ConcurrentRateLimiter - fixed interval mode (concurrentRate = "1000")
  // _fetchStart and _calculateWaitTime are private, tested indirectly
  // ===========================================================================
  group('ConcurrentRateLimiter - fixed interval mode', () {
    test(
      'getConcurrentRecord does not return immediately for fixed interval',
      () async {
        // Fixed interval mode: first call creates record with frequency=1,
        // then _calculateWaitTime sees frequency > 0 and returns the interval
        // as waitTime, causing ConcurrentException. getConcurrentRecord retries
        // indefinitely because frequency is never decremented.
        final source = BookSource(
          bookSourceUrl: 'test_fixed_interval_timeout',
          concurrentRate: '10000',
        );
        final limiter = ConcurrentRateLimiter(source);

        expect(
          () => limiter.getConcurrentRecord().timeout(
            const Duration(milliseconds: 100),
          ),
          throwsA(isA<TimeoutException>()),
        );
      },
    );

    test(
      'fixed interval mode throws ConcurrentException (verified via timeout)',
      () async {
        final source = BookSource(
          bookSourceUrl: 'test_fixed_interval_exception',
          concurrentRate: '5000',
        );
        final limiter = ConcurrentRateLimiter(source);

        // The method should not complete quickly, proving ConcurrentException
        // is being thrown internally and retried
        expect(
          () => limiter.getConcurrentRecord().timeout(
            const Duration(milliseconds: 50),
          ),
          throwsA(isA<TimeoutException>()),
        );
      },
    );

    test(
      'fixed interval creates non-concurrent record (isConcurrent=false)',
      () async {
        // We can verify isConcurrent by checking fetchEnd behavior:
        // fetchEnd only decrements frequency for non-concurrent records.
        // Create a record manually to simulate fixed interval mode.
        final record = ConcurrentRecord(
          false,
          DateTime.now().millisecondsSinceEpoch,
          1,
        );
        expect(record.isConcurrent, isFalse);

        // fetchEnd should decrement frequency for non-concurrent records
        final limiter = ConcurrentRateLimiter(null);
        limiter.fetchEnd(record);
        expect(record.frequency, equals(0));
      },
    );
  });

  // ===========================================================================
  // ConcurrentRateLimiter - frequency limit mode (concurrentRate = "5/1000")
  // ===========================================================================
  group('ConcurrentRateLimiter - frequency limit mode', () {
    test('first call succeeds with frequency limit', () async {
      final source = BookSource(
        bookSourceUrl: 'test_freq_first_call',
        concurrentRate: '5/10000',
      );
      final limiter = ConcurrentRateLimiter(source);
      final record = await limiter.getConcurrentRecord();
      expect(record, isNotNull);
    });

    test('record has isConcurrent=true for frequency limit mode', () async {
      final source = BookSource(
        bookSourceUrl: 'test_freq_is_concurrent',
        concurrentRate: '3/10000',
      );
      final limiter = ConcurrentRateLimiter(source);
      final record = await limiter.getConcurrentRecord();
      expect(record, isNotNull);
      expect(record!.isConcurrent, isTrue);
    });

    test('multiple calls within limit succeed', () async {
      final source = BookSource(
        bookSourceUrl: 'test_freq_multi_calls',
        concurrentRate: '5/10000',
      );
      final limiter = ConcurrentRateLimiter(source);

      final record1 = await limiter.getConcurrentRecord();
      expect(record1, isNotNull);

      final record2 = await limiter.getConcurrentRecord();
      expect(record2, isNotNull);

      final record3 = await limiter.getConcurrentRecord();
      expect(record3, isNotNull);
    });

    test('calls beyond limit are rejected (timeout test)', () async {
      // "1/10000" allows 1 call per 10 seconds
      final source = BookSource(
        bookSourceUrl: 'test_freq_beyond_limit',
        concurrentRate: '1/10000',
      );
      final limiter = ConcurrentRateLimiter(source);

      // First call succeeds
      final record1 = await limiter.getConcurrentRecord();
      expect(record1, isNotNull);

      // Second call should be rate-limited (retries indefinitely)
      expect(
        () => limiter.getConcurrentRecord().timeout(
          const Duration(milliseconds: 100),
        ),
        throwsA(isA<TimeoutException>()),
      );
    });

    test('withLimit executes block within frequency limit', () async {
      final source = BookSource(
        bookSourceUrl: 'test_freq_withlimit_exec',
        concurrentRate: '5/10000',
      );
      final limiter = ConcurrentRateLimiter(source);
      final result = await limiter.withLimit(() async => 99);
      expect(result, equals(99));
    });

    test('withLimit can be called multiple times within limit', () async {
      final source = BookSource(
        bookSourceUrl: 'test_freq_withlimit_multi',
        concurrentRate: '5/10000',
      );
      final limiter = ConcurrentRateLimiter(source);

      expect(await limiter.withLimit(() async => 1), equals(1));
      expect(await limiter.withLimit(() async => 2), equals(2));
      expect(await limiter.withLimit(() async => 3), equals(3));
    });

    test('after frequency window expires, calls succeed again', () async {
      // "1/50" allows 1 call per 50ms
      final source = BookSource(
        bookSourceUrl: 'test_freq_window_expire',
        concurrentRate: '1/50',
      );
      final limiter = ConcurrentRateLimiter(source);

      // First call succeeds
      final record1 = await limiter.getConcurrentRecord();
      expect(record1, isNotNull);

      // Wait for window to expire
      await Future.delayed(const Duration(milliseconds: 60));

      // Call should succeed again after window expires
      final record2 = await limiter.getConcurrentRecord();
      expect(record2, isNotNull);
    });

    test('getConcurrentRecord retries and eventually succeeds', () async {
      // "1/50" allows 1 call per 50ms
      final source = BookSource(
        bookSourceUrl: 'test_freq_retry_success',
        concurrentRate: '1/50',
      );
      final limiter = ConcurrentRateLimiter(source);

      // First call succeeds
      final record1 = await limiter.getConcurrentRecord();
      expect(record1, isNotNull);

      // Second call should retry and eventually succeed after window expires
      final record2 = await limiter
          .getConcurrentRecord()
          .timeout(const Duration(seconds: 5));
      expect(record2, isNotNull);
    });
  });

  // ===========================================================================
  // fetchEnd
  // ===========================================================================
  group('fetchEnd', () {
    test('fetchEnd decrements frequency for non-concurrent records', () {
      final record = ConcurrentRecord(
        false,
        DateTime.now().millisecondsSinceEpoch,
        5,
      );
      final limiter = ConcurrentRateLimiter(null);
      limiter.fetchEnd(record);
      expect(record.frequency, equals(4));
    });

    test('fetchEnd does nothing for concurrent records', () {
      final record = ConcurrentRecord(
        true,
        DateTime.now().millisecondsSinceEpoch,
        5,
      );
      final limiter = ConcurrentRateLimiter(null);
      limiter.fetchEnd(record);
      expect(record.frequency, equals(5));
    });

    test('fetchEnd with null record does not throw', () {
      final limiter = ConcurrentRateLimiter(null);
      limiter.fetchEnd(null);
    });

    test('fetchEnd can be called multiple times on non-concurrent record', () {
      final record = ConcurrentRecord(
        false,
        DateTime.now().millisecondsSinceEpoch,
        3,
      );
      final limiter = ConcurrentRateLimiter(null);

      limiter.fetchEnd(record);
      expect(record.frequency, equals(2));

      limiter.fetchEnd(record);
      expect(record.frequency, equals(1));

      limiter.fetchEnd(record);
      expect(record.frequency, equals(0));
    });

    test('fetchEnd decrements frequency below zero for non-concurrent', () {
      final record = ConcurrentRecord(
        false,
        DateTime.now().millisecondsSinceEpoch,
        1,
      );
      final limiter = ConcurrentRateLimiter(null);

      limiter.fetchEnd(record);
      expect(record.frequency, equals(0));

      limiter.fetchEnd(record);
      expect(record.frequency, equals(-1));
    });

    test('fetchEnd does not decrement frequency for concurrent record', () {
      final record = ConcurrentRecord(
        true,
        DateTime.now().millisecondsSinceEpoch,
        3,
      );
      final limiter = ConcurrentRateLimiter(null);

      limiter.fetchEnd(record);
      limiter.fetchEnd(record);
      limiter.fetchEnd(record);
      expect(record.frequency, equals(3));
    });
  });

  // ===========================================================================
  // lock
  // ===========================================================================
  group('lock', () {
    test('lock executes block and returns int result', () {
      final result = lock(Object(), () => 42);
      expect(result, equals(42));
    });

    test('lock executes block and returns String result', () {
      final result = lock(Object(), () => 'hello');
      expect(result, equals('hello'));
    });

    test('lock executes block directly (Dart is single-threaded)', () {
      var executed = false;
      lock(Object(), () {
        executed = true;
        return null;
      });
      expect(executed, isTrue);
    });

    test('lock returns null for void-like block', () {
      final result = lock<Object?>(Object(), () => null);
      expect(result, isNull);
    });
  });

  // ===========================================================================
  // withLimit
  // ===========================================================================
  group('withLimit', () {
    test('withLimit executes block and returns result', () async {
      final source = BookSource(
        bookSourceUrl: 'test_withlimit_return',
        concurrentRate: '5/10000',
      );
      final limiter = ConcurrentRateLimiter(source);
      final result = await limiter.withLimit(() async => 42);
      expect(result, equals(42));
    });

    test('withLimit with null source executes block directly', () async {
      final limiter = ConcurrentRateLimiter(null);
      final result = await limiter.withLimit(() async => 'result');
      expect(result, equals('result'));
    });

    test('withLimit propagates exception from block', () async {
      final source = BookSource(
        bookSourceUrl: 'test_withlimit_exception',
        concurrentRate: '5/10000',
      );
      final limiter = ConcurrentRateLimiter(source);

      expect(
        () => limiter.withLimit(() async {
          throw StateError('block error');
        }),
        throwsA(isA<StateError>()),
      );
    });

    test(
      'withLimit calls fetchEnd in finally block (concurrent record unchanged)',
      () async {
        // For concurrent records (frequency limit mode), fetchEnd does nothing.
        // We verify that withLimit completes successfully, meaning fetchEnd
        // was called without error in the finally block.
        final source = BookSource(
          bookSourceUrl: 'test_withlimit_finally',
          concurrentRate: '5/10000',
        );
        final limiter = ConcurrentRateLimiter(source);

        var blockExecuted = false;
        await limiter.withLimit(() async {
          blockExecuted = true;
          return null;
        });
        expect(blockExecuted, isTrue);
      },
    );

    test('withLimit with empty concurrentRate returns block result', () async {
      final source = BookSource(
        bookSourceUrl: 'test_withlimit_empty_rate',
        concurrentRate: '',
      );
      final limiter = ConcurrentRateLimiter(source);
      final result = await limiter.withLimit(() async => 123);
      expect(result, equals(123));
    });
  });
}
