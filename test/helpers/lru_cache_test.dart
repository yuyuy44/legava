import 'package:flutter_test/flutter_test.dart';
import 'package:legado_flutter/helpers/cache_manager.dart' show LruCache;
import 'package:legado_flutter/utils/string_extensions.dart';

/// LruCache 单元测试 - 不依赖数据库，可独立运行
///
/// 验证 LruCache 类的 LRU 行为是否与原项目 androidx.collection.LruCache 一致。
void main() {
  group('LruCache 基本操作', () {
    test('put 和 get 基础功能', () {
      final cache = LruCache<String, String>(100);
      cache.put('a', 'value_a');
      cache.put('b', 'value_b');

      expect(cache.get('a'), 'value_a');
      expect(cache.get('b'), 'value_b');
      expect(cache.get('non_existent'), isNull);
    });

    test('覆盖已存在的值', () {
      final cache = LruCache<String, String>(100);
      cache.put('a', 'first');
      cache.put('a', 'second');

      expect(cache.get('a'), 'second');
    });

    test('remove 删除条目', () {
      final cache = LruCache<String, String>(100);
      cache.put('a', 'value_a');
      final removed = cache.remove('a');

      expect(removed, 'value_a');
      expect(cache.get('a'), isNull);
      expect(cache.containsKey('a'), isFalse);
    });

    test('remove 不存在的 key 返回 null', () {
      final cache = LruCache<String, String>(100);
      expect(cache.remove('non_existent'), isNull);
    });

    test('containsKey 正确返回', () {
      final cache = LruCache<String, String>(100);
      cache.put('a', 'value_a');

      expect(cache.containsKey('a'), isTrue);
      expect(cache.containsKey('b'), isFalse);
    });

    test('clear 清空缓存', () {
      final cache = LruCache<String, String>(100);
      cache.put('a', 'value_a');
      cache.put('b', 'value_b');
      cache.clear();

      expect(cache.containsKey('a'), isFalse);
      expect(cache.containsKey('b'), isFalse);
      expect(cache.size, 0);
    });
  });

  group('LruCache LRU 淘汰策略', () {
    test('按 maxSize 淘汰最旧条目', () {
      // maxSize=2，每个条目默认 sizeOf=1
      final cache = LruCache<String, int>(2);
      cache.put('a', 1);
      cache.put('b', 2);
      cache.put('c', 3); // 应淘汰 a

      expect(cache.get('a'), isNull);
      expect(cache.get('b'), 2);
      expect(cache.get('c'), 3);
    });

    test('get 提升条目为最近使用', () {
      final cache = LruCache<String, int>(2);
      cache.put('a', 1);
      cache.put('b', 2);

      // 访问 a，使 a 成为最近使用
      cache.get('a');

      // 插入 c，应淘汰 b（最旧），保留 a
      cache.put('c', 3);

      expect(cache.get('a'), 1, reason: 'a 应被保留（最近访问过）');
      expect(cache.get('b'), isNull, reason: 'b 应被淘汰（最旧未访问）');
      expect(cache.get('c'), 3);
    });

    test('未访问的条目按插入顺序淘汰', () {
      final cache = LruCache<String, int>(3);
      cache.put('a', 1);
      cache.put('b', 2);
      cache.put('c', 3);
      // a, b, c 顺序：a 最旧

      cache.put('d', 4); // 应淘汰 a

      expect(cache.get('a'), isNull);
      expect(cache.get('b'), 2);
      expect(cache.get('c'), 3);
      expect(cache.get('d'), 4);
    });

    test('覆盖已存在值时不淘汰其他条目', () {
      final cache = LruCache<String, int>(3);
      cache.put('a', 1);
      cache.put('b', 2);
      cache.put('c', 3);

      // 覆盖 a，不应导致 b 或 c 被淘汰
      cache.put('a', 100);

      expect(cache.get('a'), 100);
      expect(cache.get('b'), 2);
      expect(cache.get('c'), 3);
      expect(cache.size, 3);
    });
  });

  group('LruCache 自定义 sizeOf', () {
    test('按字节数淘汰', () {
      // maxSize=10，sizeOf 返回字符串长度
      final cache = LruCache<String, String>(
        10,
        sizeOf: (k, v) => v.length,
      );

      // 'a'(1) + 'bb'(2) + 'ccc'(3) = 6
      cache.put('a', 'a');
      cache.put('b', 'bb');
      cache.put('c', 'ccc');
      expect(cache.size, 6);

      // 插入 'dddddd'(6)，总大小 12 > 10
      // 应淘汰 'a'(1), 'bb'(2)，剩余 'ccc'(3) + 'dddddd'(6) = 9
      cache.put('d', 'dddddd');
      expect(cache.size, 9);
      expect(cache.get('a'), isNull);
      expect(cache.get('b'), isNull);
      expect(cache.get('c'), 'ccc');
      expect(cache.get('d'), 'dddddd');
    });

    test('单值超过 maxSize 时不缓存', () {
      final cache = LruCache<String, String>(
        5,
        sizeOf: (k, v) => v.length,
      );

      // 单个值长度 6 > maxSize 5，不缓存
      cache.put('big', 'toolong');
      expect(cache.get('big'), isNull);
      expect(cache.size, 0);
    });
  });

  group('LruCache keys 快照', () {
    test('keys 返回按最近使用顺序的列表', () {
      final cache = LruCache<String, int>(10);
      cache.put('a', 1);
      cache.put('b', 2);
      cache.put('c', 3);

      // 访问 a，使其成为最近使用
      cache.get('a');

      // 顺序应为 b, c, a（按最近使用顺序）
      expect(cache.keys.toList(), ['b', 'c', 'a']);
    });

    test('keys 返回的是快照，遍历后修改不影响原遍历', () {
      final cache = LruCache<String, int>(10);
      cache.put('a', 1);
      cache.put('b', 2);
      cache.put('c', 3);

      final keysCopy = cache.keys.toList();
      // 在遍历过程中删除条目
      for (final key in keysCopy) {
        cache.remove(key);
      }

      expect(cache.size, 0);
    });
  });

  group('LruCache 与 cache_manager.dart 集成', () {
    test('memorySize() sizeOf 对齐原项目公式', () {
      // 原项目公式：40 + 2 * length
      // 创建一个使用 memorySize() 的 LruCache（与 _memoryLruCache 一致）
      // 注意：这里只能通过 import string_extensions 间接验证
      final cache = LruCache<String, dynamic>(
        1000,
        sizeOf: (k, v) => v.toString().memorySize(),
      );

      cache.put('a', 'hello'); // 'hello'.length = 5, memorySize = 40 + 2*5 = 50
      expect(cache.size, 50);

      cache.put('b', 'world'); // 同上，memorySize = 50
      expect(cache.size, 100);
    });
  });
}
