/// 复刻 `java.util.HashSet` 的迭代顺序
///
/// 原项目分组相关代码用的是 Kotlin 的 `toHashSet()`，它返回 `java.util.HashSet`，
/// 迭代顺序**不是插入序**，而是 `HashMap` 的桶序（按 `hash & (cap-1)` 升序，
/// 桶内按插入先后）。Dart 的 `Set` 字面量与 `.toSet()` 都是 `LinkedHashSet`
/// （**保插入序**），直接搬过去顺序就不一样了——而这个顺序会被
/// `TextUtils.join(",", it)` 写回 `bookSourceGroup` / `sourceGroup` 字段，
/// 所以顺序差异是可见且会持久化的。
///
/// ## 容量怎么算（这一条最容易搞错）
///
/// Kotlin 的 `Iterable.toHashSet()`（`_Collections.kt:1312`）：
/// ```kotlin
/// public fun <T> Iterable<T>.toHashSet(): HashSet<T> =
///     toCollection(HashSet<T>(mapCapacity(collectionSizeOrDefault(12))))
/// ```
/// `collectionSizeOrDefault(default)`（`Iterables.kt:39`）是
/// **`if (this is Collection<*>) this.size else default`** ——12 只是**兜底值**，
/// 对 `List`（`split` / `splitNotBlank` 的返回值都是 List）用的是**真实长度**。
/// 所以初始容量是 `mapCapacity(list.size)`，**不是**固定的 `mapCapacity(12)`。
///
/// - `mapCapacity`（`MapsJVM.kt:147`）：
///   `n < 0 -> n`；`n < 3 -> n + 1`；否则 `(n / 0.75F + 1).toInt()`。
/// - `java.util.HashMap(int initialCapacity)` 把 `threshold` 直接设成
///   `tableSizeFor(initialCapacity)`，表在**首次 put 时才分配**，容量 = 该值，
///   threshold 再改为 `容量 * 0.75`。
/// - 追加元素：`putVal` 先插入节点，再 `if (++size > threshold) resize()`。
///
/// [JavaHashSet] 按这个顺序建模；[javaHashSetOrder] 是「单一列表 + toHashSet()」
/// 的便捷封装。
///
/// 期望值由本机 JDK 25 实测校准（含随机串对拍）。
library;

/// Kotlin `mapCapacity`（`MapsJVM.kt:147`），即 `toHashSet()` 的初始容量
///
/// [_intMaxPowerTwo] 对应 Kotlin 的 `INT_MAX_POWER_OF_TWO`。
int javaMapCapacity(int expectedSize) {
  if (expectedSize < 0) return expectedSize;
  if (expectedSize < 3) return expectedSize + 1;
  if (expectedSize < _intMaxPowerTwo) {
    return (expectedSize / 0.75 + 1.0).toInt();
  }
  return 0x7FFFFFFF; // Int.MAX_VALUE
}

/// Kotlin 的 `INT_MAX_POWER_OF_TWO`（`1 shl 30`）
const int _intMaxPowerTwo = 1 << 30;

/// `java.util.HashMap.tableSizeFor`：向上取到 2 的幂（cap <= 1 时为 1）
int javaTableSizeFor(int cap) {
  if (cap <= 1) return 1;
  var n = 1;
  while (n < cap) {
    n <<= 1;
  }
  return n;
}

/// 按 `java.util.HashSet` 的迭代顺序排列 [elements]（去重，首次出现为准）
///
/// 等价于 Kotlin 的 `elements.toList().toHashSet()` —— 初始容量按
/// [javaMapCapacity]`(elements.length)` 计算。
///
/// 需要「先 toHashSet() 再 addAll / remove / add」（如 `BookSource.addGroup`、
/// 各处 `upGroup`）时请直接用 [JavaHashSet]，那里的初始容量取决于**第一个**
/// 列表的长度。
List<String> javaHashSetOrder(Iterable<String> elements) {
  final list = elements.toList();
  final set = JavaHashSet(javaMapCapacity(list.length));
  set.addAll(list);
  return set.toList();
}

/// `java.util.HashSet<String>` 的顺序复刻（只关心迭代顺序，不做泛型）
class JavaHashSet {
  /// [initialCapacity] 传给 `java.util.HashSet(int)` 的容量
  ///
  /// Kotlin `toHashSet()` 传的是 [javaMapCapacity]`(列表长度)`。
  JavaHashSet(int initialCapacity)
    : _threshold = javaTableSizeFor(initialCapacity);

  static const int _maximumCapacity = 1 << 30;

  /// 当前表容量（0 表示表尚未分配，对应 Java 里 `table == null`）
  int _capacity = 0;

  /// 扩容阈值（首次 put 前它等于 `tableSizeFor(initialCapacity)`）
  int _threshold;

  List<List<String>> _buckets = const [];

  int _size = 0;

  /// 当前元素个数
  int get length => _size;

  /// `HashSet.add`
  bool add(String element) {
    if (_contains(element)) return false;
    if (_capacity == 0) _resize(); // table == null -> resize()
    _buckets[_bucketIndex(element, _capacity)].add(element);
    // Java: if (++size > threshold) resize();
    if (++_size > _threshold) _resize();
    return true;
  }

  /// `AbstractCollection.addAll`（逐个 add）
  void addAll(Iterable<String> elements) {
    for (final e in elements) {
      add(e);
    }
  }

  /// `HashSet.remove`（Java 的 HashMap 不会缩容）
  bool remove(String element) {
    if (_capacity == 0) return false;
    final bucket = _buckets[_bucketIndex(element, _capacity)];
    final i = bucket.indexOf(element);
    if (i < 0) return false;
    bucket.removeAt(i);
    _size--;
    return true;
  }

  bool contains(String element) => _contains(element);

  bool _contains(String element) {
    if (_capacity == 0) return false;
    return _buckets[_bucketIndex(element, _capacity)].contains(element);
  }

  /// 按 `java.util.HashSet` 的迭代顺序输出
  List<String> toList() => _buckets.expand((b) => b).toList(growable: false);

  /// `HashMap.resize()`
  void _resize() {
    int newCap;
    int newThr;
    if (_capacity > 0) {
      if (_capacity >= _maximumCapacity) {
        _threshold = 0x7FFFFFFF;
        return;
      }
      newCap = _capacity << 1;
      newThr =
          (newCap < _maximumCapacity && _capacity >= 16)
              ? _threshold << 1
              : (newCap * 0.75).toInt();
    } else {
      // oldThr > 0：容量取 threshold，阈值再按 loadFactor 算
      newCap = _threshold;
      newThr = (newCap * 0.75).toInt();
    }
    final items = _buckets.expand((b) => b).toList(growable: false);
    _capacity = newCap;
    _threshold = newThr;
    _buckets = List<List<String>>.generate(newCap, (_) => <String>[]);
    for (final k in items) {
      _buckets[_bucketIndex(k, newCap)].add(k);
    }
  }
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
