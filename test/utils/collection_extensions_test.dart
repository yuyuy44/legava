import 'package:test/test.dart';
import 'package:legava_flutter/utils/collection_extensions.dart';

void main() {
  group('ListExtensions', () {
    group('fastSum', () {
      test('sums numeric list', () {
        expect([1, 2, 3, 4, 5].fastSum(), 15.0);
      });

      test('empty list returns 0', () {
        expect(<int>[].fastSum(), 0.0);
      });

      test('handles doubles', () {
        expect([1.5, 2.5, 3.0].fastSum(), 7.0);
      });
    });

    group('fastBinarySearch', () {
      test('finds existing element', () {
        final list = [1, 3, 5, 7, 9];
        final index = list.fastBinarySearch(comparison: (item) => item.compareTo(5));
        expect(index, 2);
      });

      test('returns negative for missing element', () {
        final list = [1, 3, 5, 7, 9];
        final index = list.fastBinarySearch(comparison: (item) => item.compareTo(4));
        expect(index, lessThan(0));
      });

      test('finds first element', () {
        final list = [1, 3, 5, 7, 9];
        final index = list.fastBinarySearch(comparison: (item) => item.compareTo(1));
        expect(index, 0);
      });

      test('finds last element', () {
        final list = [1, 3, 5, 7, 9];
        final index = list.fastBinarySearch(comparison: (item) => item.compareTo(9));
        expect(index, 4);
      });
    });
  });

  group('MapExtensions', () {
    group('getOrDefault', () {
      test('returns value for existing key', () {
        final map = {'a': 1, 'b': 2};
        expect(map.getOrDefault('a', 0), 1);
      });

      test('returns default for missing key', () {
        final map = {'a': 1};
        expect(map.getOrDefault('c', 0), 0);
      });
    });

    group('putIfAbsentDefault', () {
      test('returns existing value', () {
        final map = {'a': 1};
        expect(map.putIfAbsentDefault('a', 2), 1);
      });

      test('inserts and returns default', () {
        final map = {'a': 1};
        expect(map.putIfAbsentDefault('b', 2), 2);
        expect(map['b'], 2);
      });
    });

    group('mapKeys', () {
      test('transforms keys', () {
        final map = {'a': 1, 'b': 2};
        final result = map.mapKeys((k) => k.toUpperCase());
        expect(result, {'A': 1, 'B': 2});
      });
    });

    group('mapValues', () {
      test('transforms values', () {
        final map = {'a': 1, 'b': 2};
        final result = map.mapValues((v) => v * 10);
        expect(result, {'a': 10, 'b': 20});
      });
    });
  });

  group('IterableExtensions', () {
    group('fastAverage', () {
      test('calculates average', () {
        expect([1, 2, 3, 4, 5].fastAverage(), 3.0);
      });

      test('empty iterable returns 0', () {
        expect(<int>[].fastAverage(), 0.0);
      });
    });

    group('fastMax', () {
      test('finds maximum', () {
        expect([1, 5, 3, 2, 4].fastMax(), 5);
      });

      test('empty returns null', () {
        expect(<int>[].fastMax(), isNull);
      });
    });

    group('fastMin', () {
      test('finds minimum', () {
        expect([5, 1, 3, 2, 4].fastMin(), 1);
      });

      test('empty returns null', () {
        expect(<int>[].fastMin(), isNull);
      });
    });

    group('groupBy', () {
      test('groups elements by key', () {
        final items = [1, 2, 3, 4, 5, 6];
        final result = items.groupBy((i) => i % 2 == 0 ? 'even' : 'odd');
        expect(result['odd'], [1, 3, 5]);
        expect(result['even'], [2, 4, 6]);
      });
    });

    group('distinctBy', () {
      test('removes duplicates by key', () {
        final items = ['apple', 'avocado', 'banana', 'blueberry', 'cherry'];
        final result = items.distinctBy((s) => s[0]);
        expect(result.length, 3);
        expect(result[0], 'apple');
        expect(result[1], 'banana');
        expect(result[2], 'cherry');
      });

      test('no duplicates returns same list', () {
        final items = [1, 2, 3];
        final result = items.distinctBy((i) => i);
        expect(result, [1, 2, 3]);
      });
    });
  });
}
