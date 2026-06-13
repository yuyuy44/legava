import 'package:test/test.dart';
import 'package:legado_flutter/utils/result.dart';

void main() {
  group('Result', () {
    group('success', () {
      test('creates success result', () {
        final result = Result.success(42);
        expect(result.isSuccess, true);
        expect(result.value, 42);
        expect(result.error, isNull);
      });

      test('isOk is true for non-null value', () {
        final result = Result.success('hello');
        expect(result.isOk, true);
      });

      test('isErr is false', () {
        final result = Result.success(42);
        expect(result.isErr, false);
      });
    });

    group('error', () {
      test('creates error result', () {
        final result = Result<int>.error('something went wrong');
        expect(result.isSuccess, false);
        expect(result.value, isNull);
        expect(result.error, 'something went wrong');
      });

      test('isOk is false', () {
        final result = Result<int>.error('error');
        expect(result.isOk, false);
      });

      test('isErr is true', () {
        final result = Result<int>.error('error');
        expect(result.isErr, true);
      });
    });

    group('getOrThrow', () {
      test('returns value for success', () {
        final result = Result.success(42);
        expect(result.getOrThrow(), 42);
      });

      test('throws for error', () {
        final result = Result<int>.error('error');
        expect(() => result.getOrThrow(), throwsException);
      });
    });

    group('getOrElse', () {
      test('returns value for success', () {
        final result = Result.success(42);
        expect(result.getOrElse(0), 42);
      });

      test('returns default for error', () {
        final result = Result<int>.error('error');
        expect(result.getOrElse(0), 0);
      });
    });

    group('map', () {
      test('transforms success value', () {
        final result = Result.success(5);
        final mapped = result.map((v) => v * 2);
        expect(mapped.isSuccess, true);
        expect(mapped.value, 10);
      });

      test('propagates error', () {
        final result = Result<int>.error('error');
        final mapped = result.map((v) => v * 2);
        expect(mapped.isSuccess, false);
        expect(mapped.error, 'error');
      });
    });

    group('flatMap', () {
      test('chains success results', () {
        final result = Result.success(5);
        final chained = result.flatMap((v) => Result.success(v.toString()));
        expect(chained.isSuccess, true);
        expect(chained.value, '5');
      });

      test('propagates error', () {
        final result = Result<int>.error('error');
        final chained = result.flatMap((v) => Result.success(v.toString()));
        expect(chained.isSuccess, false);
      });
    });

    group('equality', () {
      test('equal success results', () {
        final r1 = Result.success(42);
        final r2 = Result.success(42);
        expect(r1 == r2, true);
      });

      test('different values not equal', () {
        final r1 = Result.success(42);
        final r2 = Result.success(43);
        expect(r1 == r2, false);
      });

      test('success and error not equal', () {
        final r1 = Result<int>.success(42);
        final r2 = Result<int>.error('error');
        expect(r1 == r2, false);
      });
    });
  });
}
