import 'package:flutter_test/flutter_test.dart';

import 'package:legava_flutter/utils/map_extensions.dart';

void main() {
  group('HashMapStringExtensions.has', () {
    test('默认区分大小写', () {
      final map = {'Name': 1};
      expect(map.has('Name'), isTrue);
      expect(map.has('name'), isFalse);
    });

    test('ignoreCase 时忽略大小写', () {
      final map = {'Name': 1};
      expect(map.has('name', ignoreCase: true), isTrue);
      expect(map.has('NAME', ignoreCase: true), isTrue);
      expect(map.has('other', ignoreCase: true), isFalse);
    });
  });

  group('HashMapStringExtensions.getIgnoreCase', () {
    test('按原键取值', () {
      final map = {'Content-Type': 'text/html'};
      expect(map.getIgnoreCase<String>('Content-Type'), 'text/html');
    });

    test('ignoreCase 时按忽略大小写取值', () {
      final map = {'Content-Type': 'text/html'};
      expect(
        map.getIgnoreCase<String>('content-type', ignoreCase: true),
        'text/html',
      );
    });

    test('类型不匹配时返回 null', () {
      final map = {'a': 1};
      expect(map.getIgnoreCase<String>('a'), isNull);
    });

    test('键不存在时返回 null', () {
      final map = {'a': 1};
      expect(map.getIgnoreCase<int>('b'), isNull);
    });
  });

  group('MutableMapExtensions.getOrPutLimit', () {
    test('键已存在时返回缓存值且不计算默认值', () {
      final map = {'a': 1};
      var computed = false;

      final result = map.getOrPutLimit('a', 5, () {
        computed = true;
        return 99;
      });

      expect(result, 1);
      expect(computed, isFalse, reason: '已命中缓存，不应再计算默认值');
    });

    test('键不存在且未达上限时写入并返回新值', () {
      final map = <String, int>{};

      final result = map.getOrPutLimit('a', 5, () => 42);

      expect(result, 42);
      expect(map['a'], 42);
      expect(map.length, 1);
    });

    test('达到上限时不写入，但仍返回计算出的值', () {
      // 已有 2 项，maxSize = 2，即已满
      final map = {'a': 1, 'b': 2};

      final result = map.getOrPutLimit('c', 2, () => 3);

      expect(result, 3, reason: '即使不写入也应返回计算值');
      expect(map.containsKey('c'), isFalse, reason: '已达上限，不应写入');
      expect(map.length, 2);
    });
  });
}
