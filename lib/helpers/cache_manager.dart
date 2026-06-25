/// 缓存管理器 - 对应原 Android 项目的 help/CacheManager.kt
///
/// 完全按照原项目逻辑实现：
/// - 使用顶层函数（对应 Kotlin object）
/// - 三级缓存：内存LRU + 文件缓存(flutter_cache_manager) + 数据库
/// - QueryTTF专用缓存
library;

import 'dart:collection'; // LinkedHashMap

import 'package:drift/drift.dart'; // Value
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/app_database_schema.dart'
    show CachesCompanion; // Drift generated companion class
import 'package:legado_flutter/utils/a_cache.dart';
import 'package:legado_flutter/utils/log_utils.dart'; // LogUtils
import 'package:legado_flutter/utils/string_extensions.dart'; // memorySize()
import '../data/entities/cache.dart';

// ==================== LruCache 实现（对应原项目 androidx.collection.LruCache）====================

/// LRU 缓存 - 对应原项目的 `androidx.collection.LruCache<K, V>`
///
/// 基于 [LinkedHashMap] 实现，按访问顺序维护条目位置：
/// - [get] 时将访问的条目提升为最近使用
/// - [put] 时若总大小超过 [maxSize]，从最近最少使用的开始淘汰
///
/// 与原项目行为对齐：
/// - 原项目使用 `LruCache<String, Any>(1024 * 1024 * 50)`
/// - 通过 `sizeOf(key, value)` 计算每个条目占用的大小
/// - 默认 sizeOf 返回 1（按条目数计），可重写为按字节数计
class LruCache<K, V> {
  /// 内部存储，使用 LinkedHashMap 维护访问顺序
  ///
  /// Dart 的 LinkedHashMap 默认按插入顺序，需在 [get] 时手动移除并重新插入以模拟访问顺序。
  final LinkedHashMap<K, V> _map = LinkedHashMap<K, V>();

  /// 最大容量（字节数或条目数，取决于 [sizeOf]）
  final int maxSize;

  /// 计算单个条目占用大小的函数
  ///
  /// 对应原项目 `LruCache.sizeOf(key, value)`，原项目默认返回 1，
  /// `memoryLruCache` 重写为 `value.toString().memorySize()`。
  final int Function(K key, V value) sizeOf;

  /// 当前已使用容量
  int _currentSize = 0;

  LruCache(this.maxSize, {int Function(K key, V value)? sizeOf})
      : sizeOf = sizeOf ?? _defaultSizeOf;

  /// 默认 sizeOf 实现，每个条目计为 1（对齐原项目默认行为）
  static int _defaultSizeOf(dynamic key, dynamic value) => 1;

  /// 当前已使用容量（对外只读）
  int get size => _currentSize;

  /// 获取值，并将其提升为最近使用 - 对应原项目 `LruCache.get(key)`
  ///
  /// 如果 key 不存在返回 null。
  /// 否则将该条目移到 LinkedHashMap 末尾（最近使用位置）。
  V? get(K key) {
    if (!_map.containsKey(key)) return null;
    // LRU: 移除并重新插入，使其成为最近使用
    final value = _map.remove(key);
    _map[key] = value as V;
    return value;
  }

  /// 插入值 - 对应原项目 `LruCache.put(key, value)`
  ///
  /// 如果单个值大小超过 [maxSize]，不缓存（对齐原项目行为）。
  /// 否则按 LRU 策略淘汰最旧条目直到能容纳新值。
  void put(K key, V value) {
    final newSize = sizeOf(key, value);

    // 如果已存在，先移除旧值
    if (_map.containsKey(key)) {
      _currentSize -= sizeOf(key, _map[key] as V);
      _map.remove(key);
    }

    // 如果单个值超过 maxSize，不缓存（对齐原项目 trimToSize 行为）
    if (newSize > maxSize) return;

    // 按LRU策略淘汰最旧条目
    while (_currentSize + newSize > maxSize && _map.isNotEmpty) {
      final oldestKey = _map.keys.first;
      final oldestValue = _map[oldestKey] as V;
      _currentSize -= sizeOf(oldestKey, oldestValue);
      _map.remove(oldestKey);
    }

    _map[key] = value;
    _currentSize += newSize;
  }

  /// 删除值 - 对应原项目 `LruCache.remove(key)`
  V? remove(K key) {
    if (!_map.containsKey(key)) return null;
    final value = _map.remove(key) as V;
    _currentSize -= sizeOf(key, value);
    return value;
  }

  /// 是否包含 key
  bool containsKey(K key) => _map.containsKey(key);

  /// 获取所有键的快照（按最近使用顺序）- 对应原项目 `LruCache.snapshot().keys`
  Iterable<K> get keys => _map.keys.toList();

  /// 清空缓存
  void clear() {
    _map.clear();
    _currentSize = 0;
  }
}

// ==================== 模块级变量（对应原项目的 private val）====================

/// QueryTTF 缓存（固定大小4）- 对应原项目的 `queryTTFMap = LruCache<String, QueryTTF>(4)`
final LruCache<String, dynamic> _queryTTFMap =
    LruCache<String, dynamic>(_queryTTFMaxSize);
const _queryTTFMaxSize = 4;

/// 内存 LRU 缓存（50MB）- 对应原项目的
/// `memoryLruCache = object : LruCache<String, Any>(1024 * 1024 * 50) { override fun sizeOf ... }`
///
/// sizeOf 重写为 `value.toString().memorySize()`：
/// - String 对象头（40字节）+ UTF-16 字符数据（2字节/字符）
/// - 与原项目 `String.memorySize()` 公式 `40 + 2 * length` 一致
final LruCache<String, dynamic> _memoryLruCache =
    LruCache<String, dynamic>(_memoryLruMaxSize, sizeOf: (k, v) {
  return v.toString().memorySize();
});
const _memoryLruMaxSize = 50 * 1024 * 1024; // 50MB

/// 文件缓存实例 - 对应原项目的 ACache.get()
/// 使用 flutter_cache_manager 实现
final _fileCache = DefaultCacheManager();

// ==================== CacheManager类（供JS调用）====================

/// CacheManager类 - 供JS环境调用
///
/// 对应原项目的 object CacheManager
/// 提供与Kotlin object相同的方法签名
class CacheManager {
  /// JS桥接实例（用于注册异步方法）
  dynamic _jsBridge;

  /// 设置JS桥接（由外部调用）
  void setJsBridge(dynamic bridge) {
    _jsBridge = bridge;
  }

  /// 保存缓存（支持过期时间）- 对应原项目 CacheManager.put()
  ///
  /// [key] 缓存键
  /// [value] 缓存值
  /// [saveTime] 保存时间（秒），0 表示永久
  void put(String key, dynamic value, {int saveTime = 0}) {
    // 如果有JS桥接，使用异步版本
    if (_jsBridge != null) {
      try {
        // 通过桥接调用异步方法
        _jsBridge.call('cachePut', [key, value.toString(), saveTime]);
        return;
      } catch (e) {
        // 原项目无 AppLog 调用
      }
    }

    // 否则只保存到内存
    cachePutMemory(key, value);
  }

  /// 保存到内存缓存 - 对应原项目 CacheManager.putMemory()
  void putMemory(String key, dynamic value) {
    cachePutMemory(key, value);
  }

  /// 从内存缓存获取 - 对应原项目 CacheManager.getFromMemory()
  dynamic getFromMemory(String key) {
    return cacheGetFromMemory(key);
  }

  /// 从内存缓存删除 - 对应原项目 CacheManager.deleteMemory()
  void deleteMemory(String key) {
    cacheDeleteMemory(key);
  }

  /// 获取字符串缓存 - 对应原项目 CacheManager.get() Line 82-88
  ///
  /// 原项目同步查询数据库: `val cache = appDb.cacheDao.get(key)`
  ///
  /// **平台限制**: Dart 中 Drift ORM 数据库操作必须是异步的，无法同步查询。
  /// 此方法采用降级策略：
  /// 1. 先同步查询内存缓存（对应原项目 memoryLruCache）
  /// 2. TODO: 数据库同步查询（Dart 平台限制，Drift 不支持同步数据库操作）
  ///
  /// 对于需要数据库结果的场景，请使用异步方法 [cacheGet]。
  String? get(String key) {
    // 如果有JS桥接，尝试通过桥接获取（桥接内部可能已缓存结果）
    if (_jsBridge != null) {
      try {
        final result = _jsBridge.call('cacheGet', [key]);
        if (result is String && result.isNotEmpty) {
          return result;
        }
      } catch (e) {
        // 原项目无 AppLog 调用
      }
    }

    // 对应原项目: val cache = appDb.cacheDao.get(key) (同步查 DB)
    // Dart 平台限制: 无法同步查询 Drift 数据库，降级为查内存缓存
    final memoryValue = cacheGetFromMemory(key);
    if (memoryValue is String && memoryValue.isNotEmpty) {
      return memoryValue;
    }

    // TODO: Dart 平台限制，无法同步查询数据库。
    // 原项目 appDb.cacheDao.get(key) 是同步操作，Dart 中 Drift ORM 仅支持异步。
    // 需要数据库结果的调用方应使用异步方法 cacheGet(key)。
    return null;
  }

  /// 获取整数缓存 - 对应原项目 CacheManager.getInt()
  int? getInt(String key) {
    final value = get(key);
    return value != null ? int.tryParse(value) : null;
  }

  /// 获取长整数缓存 - 对应原项目 CacheManager.getLong()
  int? getLong(String key) {
    final value = get(key);
    return value != null ? int.tryParse(value) : null;
  }

  /// 获取双精度缓存 - 对应原项目 CacheManager.getDouble()
  double? getDouble(String key) {
    final value = get(key);
    return value != null ? double.tryParse(value) : null;
  }

  /// 获取浮点数缓存 - 对应原项目 CacheManager.getFloat()
  double? getFloat(String key) {
    final value = get(key);
    return value != null ? double.tryParse(value) : null;
  }

  /// 获取字节数组缓存 - 对应原项目 CacheManager.getByteArray()
  Future<Uint8List?> getByteArray(String key) async {
    // 使用 ACache 获取字节数组（异步）
    final aCache = await ACache.get();
    return await aCache.getAsBytes(key);
  }

  /// 保存文件缓存 - 对应原项目 CacheManager.putFile()
  void putFile(String key, String value, {int saveTime = 0}) {
    // 如果有JS桥接，使用异步版本
    if (_jsBridge != null) {
      try {
        _jsBridge.call('cachePutFile', [key, value, saveTime]);
      } catch (e) {
        // 原项目无 AppLog 调用
      }
    }
  }

  /// 获取文件缓存 - 对应原项目 CacheManager.getFile()
  String? getFile(String key) {
    // 如果有JS桥接，尝试异步获取
    if (_jsBridge != null) {
      try {
        final result = _jsBridge.call('cacheGetFile', [key]);
        if (result is String) {
          return result;
        }
      } catch (e) {
        // 原项目无 AppLog 调用
      }
    }

    return null;
  }

  /// 删除缓存（同时删除数据库、内存、文件缓存）- 对应原项目 CacheManager.delete()
  void delete(String key) {
    // 删除内存缓存
    cacheDeleteMemory(key);

    // 如果有JS桥接，也删除数据库和文件缓存
    if (_jsBridge != null) {
      try {
        _jsBridge.call('cacheDelete', [key]);
      } catch (e) {
        // 原项目无 AppLog 调用
      }
    }
  }
}

// ==================== AppCacheManager（对应原项目的 object AppCacheManager）====================

/// 保存 QueryTTF - 对应原项目 AppCacheManager.put()
///
/// 使用 [LruCache] 自动维护 LRU 顺序，无需手动检查容量。
void appCachePut(String key, dynamic queryTTF) {
  _queryTTFMap.put(key, queryTTF);
}

/// 获取 QueryTTF - 对应原项目 AppCacheManager.getQueryTTF()
///
/// 调用 [LruCache.get] 会将该条目提升为最近使用（对齐原项目 LruCache 行为）。
dynamic appCacheGetQueryTTF(String key) {
  return _queryTTFMap.get(key);
}

/// 清除源变量缓存 - 对应原项目 AppCacheManager.clearSourceVariables()
///
/// 遍历 [_memoryLruCache] 的所有键（通过 snapshot），删除符合条件的条目。
void appCacheClearSourceVariables() {
  final keysToRemove = <String>[];
  // 使用 keys 快照避免遍历时修改
  for (final key in _memoryLruCache.keys) {
    if (key.startsWith("v_") ||
        key.startsWith("userInfo_") ||
        key.startsWith("loginHeader_") ||
        key.startsWith("sourceVariable_")) {
      keysToRemove.add(key);
    }
  }
  for (final key in keysToRemove) {
    _memoryLruCache.remove(key);
  }
}

// ==================== CacheManager（对应原项目的 object CacheManager）====================

/// 保存到内存缓存 - 对应原项目 CacheManager.putMemory()
///
/// 内部委托给 [LruCache.put]，自动处理：
/// - 已存在 key 的旧值替换
/// - 总容量超限时的 LRU 淘汰
/// - 单值超过 maxSize 时的拒绝缓存
void cachePutMemory(String key, dynamic value) {
  _memoryLruCache.put(key, value);
}

/// 从内存缓存获取 - 对应原项目 CacheManager.getFromMemory()
///
/// 调用 [LruCache.get] 会将访问的条目提升为最近使用，
/// 对齐原项目 `memoryLruCache[key]` 的 LRU 行为。
dynamic cacheGetFromMemory(String key) {
  return _memoryLruCache.get(key);
}

/// 从内存缓存删除 - 对应原项目 CacheManager.deleteMemory()
void cacheDeleteMemory(String key) {
  _memoryLruCache.remove(key);
}

/// 保存缓存(支持过期时间) - 对应原项目 CacheManager.put()
///
/// [key] 缓存键
/// [value] 缓存值
/// [saveTime] 保存时间(秒),0 表示永久
Future<void> cachePut(String key, dynamic value, {int saveTime = 0}) async {
  final deadline = saveTime == 0
      ? 0
      : DateTime.now().millisecondsSinceEpoch + saveTime * 1000;

  // Flutter 最优方案: 同时写入内存缓存,保证后续同步读取能命中
  // 这与原项目行为等效: 原项目 put() 后,get() 能立即读到
  cachePutMemory(key, value);

  // 对应原项目: when (value) { is ByteArray -> ACache.get().put(...) else -> database }
  if (value is List<int> || value is Uint8List) {
    // ByteArray 使用文件缓存(flutter_cache_manager.putFile)
    final bytes = value is Uint8List ? value : Uint8List.fromList(value);
    await _fileCache.putFile(
      key,
      bytes,
      maxAge: saveTime > 0
          ? Duration(seconds: saveTime)
          : const Duration(days: 365),
    );
  } else {
    // 其他类型使用数据库缓存
    final cache = Cache(key: key, value: value.toString(), deadline: deadline);
    await _insertCache(cache);
  }
}

/// 保存缓存（同步版本，用于 JS 桥接）- 对应原项目 CacheManager.put()
///
/// **重要说明**：
/// 原项目的 CacheManager.put() 是同步的，但 Flutter 中数据库操作必须是异步的。
/// 此方法采用"触发即忘"策略：
/// 1. 先同步写入内存缓存（保证后续 getFromMemory 能立即读到）
/// 2. 异步写入磁盘（不等待完成，避免阻塞 JS 执行）
///
/// 这与原项目行为等效：
/// - 原项目：同步写数据库，put() 后立即 get() 能读到
/// - Flutter：同步写内存 + 异步写磁盘，put() 后立即 getFromMemory() 能读到
void cachePutSync(String key, dynamic value, {int saveTime = 0}) {
  // 第一步：同步写入内存缓存（保证后续读取能命中）
  cachePutMemory(key, value);

  // 第二步：异步写入磁盘（不等待完成）
  // 使用 unawaited future，避免阻塞当前执行流
  cachePut(key, value, saveTime: saveTime)
      .then((_) {
        // 成功时静默完成
      })
      .catchError((error) {
        // 失败时记录日志，但不影响主流程
        LogUtils.w('cachePutSync 异步写入失败', tag: 'CacheManager', error: error);
      });
}

/// 获取字符串缓存 - 对应原项目 CacheManager.get() Line 82-88
Future<String?> cacheGet(String key) async {
  // 使用 Drift DAO（对应原项目 appDb.cacheDao.get(key)）
  final cache = await appDb.cacheDao.get(key);

  if (cache == null) return null;

  // 检查是否过期（对应原项目 Line 84）
  if (cache.deadline.value == 0 ||
      cache.deadline.value > DateTime.now().millisecondsSinceEpoch) {
    return cache.value.value;
  }
  return null;
}

/// 获取整数缓存 - 对应原项目 CacheManager.getInt()
Future<int?> cacheGetInt(String key) async {
  final value = await cacheGet(key);
  return value != null ? int.tryParse(value) : null;
}

/// 获取长整数缓存 - 对应原项目 CacheManager.getLong()
Future<int?> cacheGetLong(String key) async {
  final value = await cacheGet(key);
  return value != null ? int.tryParse(value) : null;
}

/// 获取双精度缓存 - 对应原项目 CacheManager.getDouble()
Future<double?> cacheGetDouble(String key) async {
  final value = await cacheGet(key);
  return value != null ? double.tryParse(value) : null;
}

/// 获取浮点数缓存 - 对应原项目 CacheManager.getFloat()
Future<double?> cacheGetFloat(String key) async {
  final value = await cacheGet(key);
  return value != null ? double.tryParse(value) : null;
}

/// 获取字节数组缓存 - 对应原项目 CacheManager.getByteArray() 使用 ACache.getAsBinary()
Future<Uint8List?> cacheGetByteArray(String key) async {
  try {
    final fileInfo = await _fileCache.getFileFromCache(key);
    if (fileInfo == null) return null;
    final bytes = await fileInfo.file.readAsBytes();
    return Uint8List.fromList(bytes);
  } catch (e) {
    return null;
  }
}

/// 保存文件缓存 - 对应原项目 CacheManager.putFile() 使用 ACache.put()
Future<void> cachePutFile(String key, String value, {int saveTime = 0}) async {
  final bytes = Uint8List.fromList(value.codeUnits);
  await _fileCache.putFile(
    key,
    bytes,
    maxAge: saveTime > 0
        ? Duration(seconds: saveTime)
        : const Duration(days: 365),
  );
}

/// 获取文件缓存 - 对应原项目 CacheManager.getFile() 使用 ACache.getAsString()
Future<String?> cacheGetFile(String key) async {
  try {
    final fileInfo = await _fileCache.getFileFromCache(key);
    if (fileInfo == null) return null;
    return await fileInfo.file.readAsString();
  } catch (e) {
    return null;
  }
}

/// 删除缓存（同时删除数据库、内存、文件缓存）- 对应原项目 CacheManager.delete()
Future<void> cacheDelete(String key) async {
  // 使用 Drift DAO（对应原项目 appDb.cacheDao.delete(key)）
  await appDb.cacheDao.deleteByKey(key);

  cacheDeleteMemory(key);
  await _fileCache.removeFile(key);
}

// ==================== 私有辅助方法 ====================

Future<void> _insertCache(Cache cache) async {
  // 使用 Drift DAO（对应原项目 appDb.cacheDao.insert(cache)）
  await appDb.cacheDao.insert(cache: _cacheToCompanion(cache));
}

/// 将 Cache 实体转换为 CachesCompanion
CachesCompanion _cacheToCompanion(Cache cache) {
  return CachesCompanion(
    key: Value(cache.key),
    value: Value(cache.value),
    deadline: Value(cache.deadline),
  );
}

// ==================== 全局单例（对应原项目的 object CacheManager）====================

/// 全局CacheManager实例
final globalCacheManager = CacheManager();
