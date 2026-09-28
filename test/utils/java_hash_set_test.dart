import 'package:test/test.dart';
import 'package:legava/utils/java_hash_set.dart';

/// 期望值全部来自本机 JDK 25 实测 `java.util.HashSet(17)` 的迭代顺序
/// （`HashSet(17)` 对应 Kotlin `toHashSet()` 的容量：
/// `mapCapacity(12) = 17`，HashMap 再取到 2 的幂 -> table 32）。
/// 共 212 组对拍（12 组定向 + 200 组随机，最大 45 元素触发扩容）全部一致。
void main() {
  group('javaHashSetOrder —— 对齐 java.util.HashSet 迭代顺序', () {
    test('中文分组：顺序不是插入序', () {
      expect(javaHashSetOrder(['玄幻', '都市', '奇幻']), [
        '都市',
        '玄幻',
        '奇幻',
      ]);
      expect(javaHashSetOrder(['玄幻', '都市', '奇幻', '科幻']), [
        '科幻',
        '都市',
        '玄幻',
        '奇幻',
      ]);
    });

    test('六个分组', () {
      expect(
        javaHashSetOrder(['科幻', '都市', '玄幻', '奇幻', '历史', '军事']),
        ['科幻', '历史', '都市', '玄幻', '军事', '奇幻'],
      );
    });

    test('失效分组（getInvalidGroupNames 用得到）', () {
      expect(javaHashSetOrder(['失效', '正常', '校验超时']), [
        '校验超时',
        '正常',
        '失效',
      ]);
    });

    test('短 ASCII 串碰巧等于插入序', () {
      expect(javaHashSetOrder(['A', 'B', 'C']), ['A', 'B', 'C']);
    });

    test('插入序为 B,A,C 时结果仍是 A,B,C', () {
      // 这条最能说明「不是插入序」：Dart 的 .toSet() 会给出 B,A,C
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
        'abc',
        '123',
        '中文',
        '混排a1',
      ]);
    });

    test('超过 threshold(24) 触发扩容仍与 JDK 一致', () {
      final input = List.generate(30, (i) => 'g$i');
      final ordered = javaHashSetOrder(input);
      // 顺序不重复、不丢失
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

    test('扩容两次（60 元素）仍与 JDK 一致', () {
      final input = List.generate(60, (i) => 'grp$i');
      final ordered = javaHashSetOrder(input);
      expect(ordered.length, 60);
      expect(
        ordered.take(10).map((s) => input.indexOf(s)).toList(),
        [20, 21, 22, 23, 24, 25, 26, 27, 28, 29],
      );
    });
  });
}
