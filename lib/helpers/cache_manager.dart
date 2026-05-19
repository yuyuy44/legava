/// 缓存管理器 - 对应原 Android 项目的 help/CacheManager.kt
///
/// 完全按照原项目逻辑实现：
/// - 使用顶层函数（对应 Kotlin object）
/// - 三级缓存：内存LRU + 文件缓存(flutter_cache_manager) + 数据库
/// - QueryTTF专用缓存
library;

import 'package:drift/drift.dart'; // Value
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/app_database_schema.dart'
    show CachesCompanion; // Drift generated companion class
import 'package:legado_flutter/utils/a_cache.dart';
import 'package:legado_flutter/utils/log_utils.dart'; // LogUtils
import '../data/entities/cache.dart';

// ==================== 模块级变量（对应原项目的 private val）====================

/// QueryTTF 缓存（固定大小4）- 对应原项目的 queryTTFMap
final _queryTTFMap = <String, dynamic>{};
const _queryTTFMaxSize = 4;

/// 内存 LRU 缓存（50MB）- 对应原项目的 memoryLruCache
final _memoryLruCache = <String, dynamic>{};
const _memoryLruMaxSize = 50 * 1024 * 1024; // 50MB
int _memoryLruCurrentSize = 0;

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
        print('CacheManager.put 桥接调用失败: $e');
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

  /// 获取字符串缓存 - 对应原项目 CacheManager.get()
  String get(String key) {
    // 如果有JS桥接，尝试异步获取
    if (_jsBridge != null) {
      try {
        final result = _jsBridge.call('cacheGet', [key]);
        if (result is String && result.isNotEmpty) {
          return result;
        }
      } catch (e) {
        print('CacheManager.get 桥接调用失败: $e');
      }
    }

    // 否则返回空字符串
    return '';
  }

  /// 获取整数缓存 - 对应原项目 CacheManager.getInt()
  int? getInt(String key) {
    final value = get(key);
    return value.isNotEmpty ? int.tryParse(value) : null;
  }

  /// 获取长整数缓存 - 对应原项目 CacheManager.getLong()
  int? getLong(String key) {
    final value = get(key);
    return value.isNotEmpty ? int.tryParse(value) : null;
  }

  /// 获取双精度缓存 - 对应原项目 CacheManager.getDouble()
  double? getDouble(String key) {
    final value = get(key);
    return value.isNotEmpty ? double.tryParse(value) : null;
  }

  /// 获取浮点数缓存 - 对应原项目 CacheManager.getFloat()
  double? getFloat(String key) {
    final value = get(key);
    return value.isNotEmpty ? double.tryParse(value) : null;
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
        print('CacheManager.putFile 桥接调用失败: $e');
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
        print('CacheManager.getFile 桥接调用失败: $e');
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
        print('CacheManager.delete 桥接调用失败: $e');
      }
    }
  }
}

// ==================== AppCacheManager（对应原项目的 object AppCacheManager）====================

/// 保存 QueryTTF - 对应原项目 AppCacheManager.put()
void appCachePut(String key, dynamic queryTTF) {
  if (_queryTTFMap.length >= _queryTTFMaxSize) {
    _queryTTFMap.remove(_queryTTFMap.keys.first);
  }
  _queryTTFMap[key] = queryTTF;
}

/// 获取 QueryTTF - 对应原项目 AppCacheManager.getQueryTTF()
dynamic appCacheGetQueryTTF(String key) {
  return _queryTTFMap[key];
}

/// 清除源变量缓存 - 对应原项目 AppCacheManager.clearSourceVariables()
void appCacheClearSourceVariables() {
  final keysToRemove = <String>[];
  for (final key in _memoryLruCache.keys) {
    if (key.startsWith("v_") ||
        key.startsWith("userInfo_") ||
        key.startsWith("loginHeader_") ||
        key.startsWith("sourceVariable_")) {
      keysToRemove.add(key);
    }
  }
  for (final key in keysToRemove) {
    _memoryLruRemove(key);
  }
}

// ==================== CacheManager（对应原项目的 object CacheManager）====================

/// 估算对象占用的内存（字节）- 对应原项目的 memorySize()
int _estimateMemorySize(dynamic value) {
  if (value is String) {
    return value.length * 2; // UTF-16 每个字符 2 字节
  } else if (value is List<int> || value is Uint8List) {
    return (value as List).length;
  }
  return value.toString().length * 2;
}

/// 保存到内存缓存 - 对应原项目 CacheManager.putMemory()
void cachePutMemory(String key, dynamic value) {
  final size = _estimateMemorySize(value);

  // 如果单个值超过最大限制，不缓存
  if (size > _memoryLruMaxSize) return;

  // 移除旧值
  if (_memoryLruCache.containsKey(key)) {
    _memoryLruCurrentSize -= _estimateMemorySize(_memoryLruCache[key]);
  }

  // 如果超出限制，移除最旧的条目（LRU策略）
  while (_memoryLruCurrentSize + size > _memoryLruMaxSize &&
      _memoryLruCache.isNotEmpty) {
    final oldestKey = _memoryLruCache.keys.first;
    _memoryLruCurrentSize -= _estimateMemorySize(_memoryLruCache[oldestKey]);
    _memoryLruCache.remove(oldestKey);
  }

  _memoryLruCache[key] = value;
  _memoryLruCurrentSize += size;
}

/// 从内存缓存获取 - 对应原项目 CacheManager.getFromMemory()
dynamic cacheGetFromMemory(String key) {
  return _memoryLruCache[key];
}

/// 从内存缓存删除 - 对应原项目 CacheManager.deleteMemory()
void _memoryLruRemove(String key) {
  if (_memoryLruCache.containsKey(key)) {
    _memoryLruCurrentSize -= _estimateMemorySize(_memoryLruCache[key]);
    _memoryLruCache.remove(key);
  }
}

void cacheDeleteMemory(String key) {
  _memoryLruRemove(key);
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
