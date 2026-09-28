/// 复刻 `java.util.HashSet` 的迭代顺序
///
/// 原项目分组相关代码用的是 Kotlin 的 `toHashSet()`，它返回 `java.util.HashSet`，
/// 迭代顺序**不是插入序**，而是 `HashMap` 的桶序（按 `hash & (cap-1)` 升序，
/// 桶内按插入先后）。Dart 的 `Set` 字面量与 `.toSet()` 都是 `LinkedHashSet`
/// （**保插入序**），直接搬过去顺序就不一样了——而这个顺序会被
/// `TextUtils.join(",", it)` 写回 `bookSourceGroup` / `sourceGroup` 字段，
/// 所以顺序差异是可见且会持久化的。
///
/// 容量对齐 Kotlin 的 `toHashSet()`：
/// `HashSet(mapCapacity(collectionSizeOrDefault(12)))`，
/// `mapCapacity(12) = (12 / 0.75 + 1).toInt() = 17`，`HashMap` 再向上取到
/// 2 的幂 -> table size 32。
///
/// 期望值由本机 JDK 25 实测校准（含随机串对拍）。
library;

/// 按 `java.util.HashSet` 的迭代顺序排列 [elements]（去重，首次出现为准）
List<String> javaHashSetOrder(Iterable<String> elements) {
  var capacity = 32;
  var threshold = (capacity * 0.75).floor(); // 24
  var buckets = <List<String>>[];
  var size = 0;

  void rebuild(int newCapacity, List<String> items) {
    capacity = newCapacity;
    threshold = (capacity * 0.75).floor();
    buckets = List<List<String>>.generate(capacity, (_) => <String>[]);
    for (final k in items) {
      buckets[_bucketIndex(k, capacity)].add(k);
    }
  }

  rebuild(32, const <String>[]);

  final seen = <String>{};
  for (final e in elements) {
    if (!seen.add(e)) continue;
    buckets[_bucketIndex(e, capacity)].add(e);
    size++;
    // Java: if (++size > threshold) resize()
    if (size > threshold) {
      rebuild(capacity * 2, buckets.expand((b) => b).toList());
    }
  }

  return buckets.expand((b) => b).toList();
}

/// 桶索引：HashMap.hash(key) & (capacity - 1)
int _bucketIndex(String key, int capacity) =>
    _spread(_javaStringHashCode(key)) & (capacity - 1);

/// `HashMap.hash` 的扰动：`h ^ (h >>> 16)`
///
/// [_javaStringHashCode] 返回的是无符号 32 位（非负），所以 `>>` 即 `>>>`。
int _spread(int h) => (h ^ (h >> 16)) & 0xFFFFFFFF;

/// `java.lang.String.hashCode()`：`s[0]*31^(n-1) + ... + s[n-1]`
///
/// 按 UTF-16 code unit 逐个累加（与 Java 的 `char` 一致），并按 32 位截断。
int _javaStringHashCode(String s) {
  var h = 0;
  for (var i = 0; i < s.length; i++) {
    h = (31 * h + s.codeUnitAt(i)) & 0xFFFFFFFF;
  }
  return h;
}
