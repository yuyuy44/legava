
/// Map 扩展方法 - 对应原项目的 utils/MapExtensions.kt
library;

/// 大小写不敏感的键检查（对应原项目 `HashMap<String, *>.has`）
///
/// [key] 查找的键
/// [ignoreCase] 是否忽略大小写
///
/// 返回: 是否包含该键
extension HashMapStringExtensions on Map<String, dynamic> {
  bool has(String key, {bool ignoreCase = false}) {
    if (!ignoreCase) return containsKey(key);
    for (final k in keys) {
      if (k.toLowerCase() == key.toLowerCase()) {
        return true;
      }
    }
    return false;
  }

  /// 大小写不敏感的值获取（对应原项目 `HashMap<String, T>.get`）
  ///
  /// [key] 查找的键
  /// [ignoreCase] 是否忽略大小写
  ///
  /// 返回: 对应的值，不存在返回 null
  T? getIgnoreCase<T>(String key, {bool ignoreCase = false}) {
    if (!ignoreCase) {
      final value = this[key];
      return value is T ? value : null;
    }
    for (final entry in entries) {
      if (entry.key.toLowerCase() == key.toLowerCase()) {
        return entry.value is T ? entry.value as T : null;
      }
    }
    return null;
  }
}

/// 带大小限制的 getOrPut（对应原项目 `MutableMap<K, V>.getOrPutLimit`）
///
/// 如果 [key] 已存在则返回缓存值，否则调用 [defaultValue] 计算新值。
/// 仅当 Map 大小小于 [maxSize] 时才将新值存入 Map。
///
/// [key] 缓存键
/// [maxSize] 最大缓存大小
/// [defaultValue] 默认值计算函数
///
/// 返回: 缓存值或新计算的值
extension MutableMapExtensions<K, V> on Map<K, V> {
  V getOrPutLimit(K key, int maxSize, V Function() defaultValue) {
    if (containsKey(key)) {
      return this[key] as V;
    }
    final value = defaultValue();
    if (length < maxSize) {
      this[key] = value;
    }
    return value;
  }
}
