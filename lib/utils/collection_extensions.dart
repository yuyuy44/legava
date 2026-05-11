/// 集合扩展方法
/// 
/// 对应原项目: io.legado.app.utils.CollectionExtensions.kt
/// 
/// 提供List、Map等集合的扩展功能
/// 
/// 注意：部分功能可使用 collection 包替代
/// ```dart
/// import 'package:collection/collection.dart';
/// list.groupBy(keySelector);  // 分组
/// list.distinct();            // 去重
/// ```
library;

/// List扩展
extension ListExtensions<T> on List<T> {
  /// 快速求和（Float列表）
  double fastSum() {
    var sum = 0.0;
    for (final item in this) {
      if (item is num) {
        sum += item.toDouble();
      }
    }
    return sum;
  }
  
  /// 快速二分查找
  /// 
  /// [fromIndex] 起始索引
  /// [toIndex] 结束索引
  /// [comparison] 比较函数，返回负数、0或正数
  int fastBinarySearch({
    int fromIndex = 0,
    int? toIndex,
    required int Function(T) comparison,
  }) {
    final end = toIndex ?? length;
    
    if (fromIndex > end) {
      throw ArgumentError('fromIndex ($fromIndex) is greater than toIndex ($end).');
    }
    if (fromIndex < 0) {
      throw RangeError.range(fromIndex, 0, length, 'fromIndex');
    }
    if (end > length) {
      throw RangeError.range(end, 0, length, 'toIndex');
    }
    
    var low = fromIndex;
    var high = end - 1;
    
    while (low <= high) {
      final mid = (low + high) >> 1; // 无符号右移
      final midVal = this[mid];
      final cmp = comparison(midVal);
      
      if (cmp < 0) {
        low = mid + 1;
      } else if (cmp > 0) {
        high = mid - 1;
      } else {
        return mid; // 找到
      }
    }
    
    return -(low + 1); // 未找到
  }
  
  /// 基于选择器的二分查找
  /// 
  /// [key] 查找的键
  /// [selector] 选择器函数
  int fastBinarySearchBy<K extends Comparable<K>>(
    K? key, {
    int fromIndex = 0,
    int? toIndex,
    required K? Function(T) selector,
  }) {
    return fastBinarySearch(
      fromIndex: fromIndex,
      toIndex: toIndex,
      comparison: (item) {
        final selected = selector(item);
        if (selected == null && key == null) return 0;
        if (selected == null) return -1;
        if (key == null) return 1;
        return selected.compareTo(key);
      },
    );
  }
}

/// MutableList扩展
extension MutableListExtensions<T> on List<T> {
  /// 移除并返回最后一个元素
  T removeLastElement() {
    if (isEmpty) {
      throw StateError('List is empty.');
    }
    return removeAt(length - 1);
  }
}

/// Map扩展
extension MapExtensions<K, V> on Map<K, V> {
  /// 安全获取值，如果key不存在则返回默认值
  V getOrDefault(K key, V defaultValue) {
    return this[key] ?? defaultValue;
  }
  
  /// 如果key不存在则设置默认值
  V putIfAbsentDefault(K key, V defaultValue) {
    return putIfAbsent(key, () => defaultValue);
  }
  
  /// 过滤null值
  Map<K, V> filterNotNullValues() {
    return Map.fromEntries(
      entries.where((entry) => entry.value != null),
    );
  }
  
  /// 转换key
  Map<R, V> mapKeys<R>(R Function(K) transform) {
    return Map.fromEntries(
      entries.map((entry) => MapEntry(transform(entry.key), entry.value)),
    );
  }
  
  /// 转换value
  Map<K, R> mapValues<R>(R Function(V) transform) {
    return Map.fromEntries(
      entries.map((entry) => MapEntry(entry.key, transform(entry.value))),
    );
  }
}

/// Iterable扩展
extension IterableExtensions<T> on Iterable<T> {
  /// 快速求和
  double fastSum() {
    var sum = 0.0;
    for (final item in this) {
      if (item is num) {
        sum += item.toDouble();
      }
    }
    return sum;
  }
  
  /// 快速平均值
  double fastAverage() {
    final list = toList();
    if (list.isEmpty) return 0.0;
    return list.fastSum() / list.length;
  }
  
  /// 快速最大值
  T? fastMax([int Function(T, T)? compare]) {
    final list = toList();
    if (list.isEmpty) return null;
    
    var max = list[0];
    for (var i = 1; i < list.length; i++) {
      final cmp = compare != null ? compare(list[i], max) : _compareDynamic(list[i], max);
      if (cmp > 0) {
        max = list[i];
      }
    }
    return max;
  }
  
  /// 快速最小值
  T? fastMin([int Function(T, T)? compare]) {
    final list = toList();
    if (list.isEmpty) return null;
    
    var min = list[0];
    for (var i = 1; i < list.length; i++) {
      final cmp = compare != null ? compare(list[i], min) : _compareDynamic(list[i], min);
      if (cmp < 0) {
        min = list[i];
      }
    }
    return min;
  }
  
  /// 动态比较辅助
  int _compareDynamic(dynamic a, dynamic b) {
    if (a is Comparable) {
      return a.compareTo(b);
    }
    return a.toString().compareTo(b.toString());
  }
  
  /// 分组
  /// 
  /// 使用 collection 包的 groupBy 扩展方法
  /// 
  /// 示例：
  /// ```dart
  /// import 'package:collection/collection.dart';
  /// final byAge = users.groupBy((u) => u.age);
  /// // {25: [user1, user2], 30: [user3]}
  /// ```
  Map<K, List<T>> groupBy<K>(K Function(T) keySelector) {
    // 使用自定义实现，保持API一致性
    final map = <K, List<T>>{};
    for (final item in this) {
      final key = keySelector(item);
      map.putIfAbsent(key, () => []).add(item);
    }
    return map;
  }
  
  /// 去重（基于选择器）
  List<T> distinctBy<K>(K Function(T) keySelector) {
    final seen = <K>{};
    final result = <T>[];
    
    for (final item in this) {
      final key = keySelector(item);
      if (seen.add(key)) {
        result.add(item);
      }
    }
    
    return result;
  }
}
