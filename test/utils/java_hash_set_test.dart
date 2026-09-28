import 'package:test/test.dart';
import 'package:legava/utils/java_hash_set.dart';

/// 期望值全部来自本机 JDK 25 实测（见文档「待办 21 / 22」）。
///
/// **注意容量**：Kotlin `toHashSet()` 用的是
/// `mapCapacity(collectionSizeOrDefault(12))`，而
/// `collectionSizeOrDefault(default)` = `if (this is Collection<*>) size else default`
/// ——对 `List` 用的是**真实长度**，12 只是兜底。所以初始容量随列表长度变化，
/// 早先按固定 `mapCapacity(12)` 实现的版本在短列表上是错的（已修）。
///
/// 对拍规模：949 组（定向 + 随机，长度 1..50，含 toHashSet / addAll 两段 /
/// remove+add 三种模式），Dart 与 JDK 输出全一致。
void main() {
  group('javaMapCapacity —— Kotlin MapsJVM.kt:147', () {
    test('小尺寸走 expectedSize + 1', () {
      expect(javaMapCapacity(0), 1);
      expect(javaMapCapacity(1), 2);
      expect(javaMapCapacity(2), 3);
    });

    test('其余走 (n / 0.75F + 1).toInt()', () {
      expect(javaMapCapacity(3), 5);
      expect(javaMapCapacity(6), 9);
      expect(javaMapCapacity(12), 17);
      expect(javaMapCapacity(30), 41);
      expect(javaMapCapacity(60), 81);
    });
  });

  group('javaTableSizeFor —— java.util.HashMap.tableSizeFor', () {
    test('向上取到 2 的幂', () {
      expect(javaTableSizeFor(0), 1);
      expect(javaTableSizeFor(1), 1);
      expect(javaTableSizeFor(2), 2);
      expect(javaTableSizeFor(3), 4);
      expect(javaTableSizeFor(5), 8);
      expect(javaTableSizeFor(17), 32);
    });
  });

  group('javaHashSetOrder —— 对齐 java.util.HashSet 迭代顺序', () {
    test('三个中文分组：桶序碰巧等于插入序', () {
      expect(javaHashSetOrder(['玄幻', '都市', '奇幻']), [
        '玄幻',
        '都市',
        '奇幻',
      ]);
      expect(javaHashSetOrder(['玄幻', '都市', '奇幻', '科幻']), [
        '玄幻',
        '都市',
        '科幻',
        '奇幻',
      ]);
    });

    test('六个分组：顺序与插入序不同（这条最能说明问题）', () {
      // Dart 的 .toSet()（LinkedHashSet）会给出 科幻,都市,玄幻,奇幻,历史,军事
      expect(
        javaHashSetOrder(['科幻', '都市', '玄幻', '奇幻', '历史', '军事']),
        ['都市', '科幻', '历史', '玄幻', '军事', '奇幻'],
      );
    });

    test('失效分组（getInvalidGroupNames 用得到）', () {
      expect(javaHashSetOrder(['失效', '正常', '校验超时']), [
        '正常',
        '失效',
        '校验超时',
      ]);
    });

    test('短 ASCII 串碰巧等于插入序', () {
      expect(javaHashSetOrder(['A', 'B', 'C']), ['A', 'B', 'C']);
    });

    test('插入序为 B,A,C 时结果仍是 A,B,C', () {
      expect(javaHashSetOrder(['B', 'A', 'C']), ['A', 'B', 'C']);
    });

    test('去重，保留首次出现', () {
      expect(javaHashSetOrder(['a', 'a', 'b']), ['a', 'b']);
    });

    test('单元素与空输入', () {
      expect(javaHashSetOrder(['x']), ['x']);
      expect(javaHashSetOrder([]), <String>[]);
    });

    test('混排', () {
      expect(javaHashSetOrder(['中文', 'abc', '123', '混排a1']), [
        '混排a1',
        '123',
        '中文',
        'abc',
      ]);
    });

    test('30 元素：容量由长度决定（cap=41 -> table 64）', () {
      final input = List.generate(30, (i) => 'g$i');
      final ordered = javaHashSetOrder(input);
      expect(ordered.length, 30);
      expect(ordered.toSet().length, 30);
      // 前 10 个在原输入中的索引，来自 JDK 实测
      expect(ordered.take(10).map((s) => input.indexOf(s)).toList(), [
        11,
        10,
        13,
        12,
        15,
        14,
        17,
        16,
        19,
        18,
      ]);
    });

    test('60 元素（cap=81 -> table 128）', () {
      final input = List.generate(60, (i) => 'grp$i');
      final ordered = javaHashSetOrder(input);
      expect(ordered.length, 60);
      expect(
        ordered.take(10).map((s) => input.indexOf(s)).toList(),
        [20, 21, 22, 23, 24, 25, 26, 27, 28, 29],
      );
    });
  });

  group('JavaHashSet —— 两段式 addAll / remove+add', () {
    test('addGroup：先按第一个列表定容量，再 addAll 第二段', () {
      // 对应 BookSource.addGroup：toHashSet(原分组) + addAll(新分组)
      final first = ['玄幻', '都市'];
      final set = JavaHashSet(javaMapCapacity(first.length));
      set.addAll(first);
      set.addAll(['奇幻', '科幻', '历史', '军事']);
      expect(set.toList(), [
        '玄幻',
        '军事',
        '都市',
        '科幻',
        '历史',
        '奇幻',
      ]);
    });

    test('upGroup：remove 后再 add', () {
      // 对应各处 upGroup：toHashSet(分组) -> remove(old) -> add(new)
      final parts = ['玄幻', '都市', '奇幻'];
      final set = JavaHashSet(javaMapCapacity(parts.length));
      set.addAll(parts);
      set.remove('都市');
      set.add('科幻');
      expect(set.toList(), ['玄幻', '科幻', '奇幻']);
    });

    test('remove 不存在的元素返回 false，且不影响顺序', () {
      final parts = ['玄幻', '都市', '奇幻'];
      final set = JavaHashSet(javaMapCapacity(parts.length));
      set.addAll(parts);
      expect(set.remove('不存在'), isFalse);
      expect(set.length, 3);
      expect(set.toList(), ['玄幻', '都市', '奇幻']);
    });
  });
}
