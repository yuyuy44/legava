import 'dart:async';

import 'package:test/test.dart';
import 'package:legava/helpers/executor_service.dart';

void main() {
  group('GlobalExecutor', () {
    late GlobalExecutor executor;

    setUp(() {
      executor = GlobalExecutor();
    });

    tearDown(() {
      executor.clearQueue();
    });

    group('initial state', () {
      test('queueLength is 0 on fresh instance', () {
        expect(executor.queueLength, 0);
      });

      test('isExecuting is false on fresh instance', () {
        expect(executor.isExecuting, isFalse);
      });
    });

    group('execute', () {
      test('completes async task successfully', () async {
        var executed = false;
        await executor.execute(() async {
          executed = true;
        });
        expect(executed, isTrue);
      });

      test('completes when task does nothing', () async {
        // Empty task should still complete without error
        await executor.execute(() async {});
      });

      test('returns Future that completes after task finishes', () async {
        var completed = false;
        final future = executor.execute(() async {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        });
        // Before awaiting, the task may or may not have completed
        await future;
        completed = true;
        expect(completed, isTrue);
      });
    });

    group('submit', () {
      test('returns value from async task', () async {
        final result = await executor.submit<int>(() async {
          return 42;
        });
        expect(result, 42);
      });

      test('returns string value from async task', () async {
        final result = await executor.submit<String>(() async {
          return 'hello';
        });
        expect(result, 'hello');
      });

      test('returns null from async task with nullable type', () async {
        final result = await executor.submit<String?>(() async {
          return null;
        });
        expect(result, isNull);
      });

      test('returns complex object from async task', () async {
        final result = await executor.submit<List<int>>(() async {
          return [1, 2, 3];
        });
        expect(result, [1, 2, 3]);
      });

      test('returns Map from async task', () async {
        final result = await executor.submit<Map<String, int>>(() async {
          return {'a': 1, 'b': 2};
        });
        expect(result, {'a': 1, 'b': 2});
      });
    });

    group('queueLength', () {
      test('is 0 when no tasks are queued', () {
        expect(executor.queueLength, 0);
      });

      test('increases when tasks are enqueued faster than processed', () async {
        // Use a completer to hold the first task open
        final blocker = Completer<void>();
        final futures = <Future<void>>[];

        // Enqueue 3 tasks; the first one blocks
        futures.add(executor.execute(() => blocker.future));
        futures.add(executor.execute(() async {}));
        futures.add(executor.execute(() async {}));

        // Allow a microtask turn so _processQueue picks up the first task
        await Future<void>.delayed(Duration.zero);

        // The first task is executing, the other two should be in the queue
        expect(executor.queueLength, 2);

        // Unblock and let all finish
        blocker.complete();
        await Future.wait(futures);
      });

      test('returns 0 after all tasks complete', () async {
        await executor.execute(() async {});
        await executor.execute(() async {});
        expect(executor.queueLength, 0);
      });
    });

    group('isExecuting', () {
      test('is true while a task is running', () async {
        final blocker = Completer<void>();
        final future = executor.execute(() => blocker.future);

        // Let the event loop start processing
        await Future<void>.delayed(Duration.zero);

        expect(executor.isExecuting, isTrue);

        blocker.complete();
        await future;
      });

      test('is false after all tasks complete', () async {
        await executor.execute(() async {});
        expect(executor.isExecuting, isFalse);
      });

      test('is false on a fresh instance', () {
        expect(executor.isExecuting, isFalse);
      });
    });

    group('clearQueue', () {
      test('removes all pending tasks from the queue', () async {
        final blocker = Completer<void>();
        final future = executor.execute(() => blocker.future);

        // Let the first task start
        await Future<void>.delayed(Duration.zero);

        // Enqueue more tasks
        unawaited(executor.execute(() async {}));
        unawaited(executor.execute(() async {}));

        expect(executor.queueLength, 2);

        executor.clearQueue();

        expect(executor.queueLength, 0);
        expect(executor.isExecuting, isFalse);

        // Unblock the first task (which was already being processed)
        blocker.complete();
        await future;
      });

      test('sets isExecuting to false', () async {
        final blocker = Completer<void>();
        final future = executor.execute(() => blocker.future);

        await Future<void>.delayed(Duration.zero);
        expect(executor.isExecuting, isTrue);

        executor.clearQueue();
        expect(executor.isExecuting, isFalse);

        blocker.complete();
        await future;
      });

      test('does nothing on an already empty queue', () {
        expect(executor.queueLength, 0);
        executor.clearQueue();
        expect(executor.queueLength, 0);
        expect(executor.isExecuting, isFalse);
      });
    });

    group('serial execution ordering', () {
      test('tasks execute in FIFO order', () async {
        final order = <int>[];

        await executor.execute(() async {
          order.add(1);
        });
        await executor.execute(() async {
          order.add(2);
        });
        await executor.execute(() async {
          order.add(3);
        });

        expect(order, [1, 2, 3]);
      });

      test('tasks with delays execute in order', () async {
        final order = <int>[];

        // Submit all at once, they should still execute in order
        final f1 = executor.execute(() async {
          await Future<void>.delayed(const Duration(milliseconds: 30));
          order.add(1);
        });
        final f2 = executor.execute(() async {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          order.add(2);
        });
        final f3 = executor.execute(() async {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          order.add(3);
        });

        await Future.wait([f1, f2, f3]);
        expect(order, [1, 2, 3]);
      });

      test('submit tasks execute in FIFO order', () async {
        final order = <String>[];

        final r1 = executor.submit<String>(() async {
          order.add('a');
          return 'A';
        });
        final r2 = executor.submit<String>(() async {
          order.add('b');
          return 'B';
        });
        final r3 = executor.submit<String>(() async {
          order.add('c');
          return 'C';
        });

        final results = await Future.wait([r1, r2, r3]);
        expect(order, ['a', 'b', 'c']);
        expect(results, ['A', 'B', 'C']);
      });

      test('mixed execute and submit tasks run in order', () async {
        final order = <String>[];

        final f1 = executor.execute(() async {
          order.add('execute');
        });
        final r1 = executor.submit<int>(() async {
          order.add('submit');
          return 99;
        });
        final f2 = executor.execute(() async {
          order.add('execute2');
        });

        await Future.wait([f1, r1, f2]);
        expect(order, ['execute', 'submit', 'execute2']);
        expect(await r1, 99);
      });
    });

    group('error propagation through Completer', () {
      test('execute propagates exception to caller', () async {
        expect(
          executor.execute(() async {
            throw StateError('test error');
          }),
          throwsA(isA<StateError>()),
        );
      });

      test('submit propagates exception to caller', () async {
        expect(
          executor.submit<int>(() async {
            throw ArgumentError('bad arg');
          }),
          throwsA(isA<ArgumentError>()),
        );
      });

      test('execute propagates generic Exception', () async {
        expect(
          executor.execute(() async {
            throw Exception('generic');
          }),
          throwsA(isA<Exception>()),
        );
      });

      test('submit propagates generic Exception', () async {
        expect(
          executor.submit<String>(() async {
            throw Exception('fail');
          }),
          throwsA(isA<Exception>()),
        );
      });

      test('error in one task does not prevent subsequent tasks', () async {
        // First task throws
        try {
          await executor.execute(() async {
            throw Exception('first fails');
          });
        } catch (_) {
          // swallow
        }

        // Second task should still run
        var secondRan = false;
        await executor.execute(() async {
          secondRan = true;
        });
        expect(secondRan, isTrue);
      });

      test('error in submit does not prevent subsequent tasks', () async {
        try {
          await executor.submit<int>(() async {
            throw Exception('submit fails');
          });
        } catch (_) {
          // swallow
        }

        final result = await executor.submit<int>(() async {
          return 100;
        });
        expect(result, 100);
      });

      test('multiple errors are each propagated to their callers', () async {
        final f1 = executor.execute(() async {
          throw StateError('err1');
        });
        final f2 = executor.execute(() async {
          throw RangeError('err2');
        });

        expect(f1, throwsA(isA<StateError>()));
        expect(f2, throwsA(isA<RangeError>()));
      });
    });

    group('edge cases', () {
      test('single task executes and completes', () async {
        var ran = false;
        await executor.execute(() async {
          ran = true;
        });
        expect(ran, isTrue);
        expect(executor.queueLength, 0);
        expect(executor.isExecuting, isFalse);
      });

      test('single submit task returns value', () async {
        final result = await executor.submit<int>(() async => 7);
        expect(result, 7);
        expect(executor.queueLength, 0);
        expect(executor.isExecuting, isFalse);
      });

      test('many tasks execute serially', () async {
        const count = 50;
        final order = <int>[];
        final futures = <Future<void>>[];

        for (var i = 0; i < count; i++) {
          futures.add(executor.execute(() async {
            order.add(i);
          }));
        }

        await Future.wait(futures);
        expect(order.length, count);
        for (var i = 0; i < count; i++) {
          expect(order[i], i);
        }
      });

      test('many submit tasks return values in order', () async {
        const count = 50;
        final futures = <Future<int>>[];

        for (var i = 0; i < count; i++) {
          futures.add(executor.submit<int>(() async => i * 2));
        }

        final results = await Future.wait(futures);
        for (var i = 0; i < count; i++) {
          expect(results[i], i * 2);
        }
      });

      test('queueLength is 0 after empty queue processes', () async {
        // No tasks added
        expect(executor.queueLength, 0);
      });

      test('clearQueue on idle executor is safe', () {
        executor.clearQueue();
        expect(executor.queueLength, 0);
        expect(executor.isExecuting, isFalse);
      });

      test('task that completes synchronously inside async', () async {
        final result = await executor.submit<int>(() async {
          return 1;
        });
        expect(result, 1);
      });

      test('rapidly enqueued tasks all complete', () async {
        var counter = 0;
        final futures = <Future<void>>[];

        for (var i = 0; i < 100; i++) {
          futures.add(executor.execute(() async {
            counter++;
          }));
        }

        await Future.wait(futures);
        expect(counter, 100);
      });
    });
  });
}
