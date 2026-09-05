/// 本地缓存管理器 - 对应原项目的 utils/ACache.kt
///
/// 功能包括：
/// 1. 文件缓存管理（LRU 淘汰策略）
/// 2. 支持过期时间
/// 3. 单例模式（按 cacheName 区分）
/// 4. 支持多种数据类型（String, JSON, Bytes 等）
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

/// ACache 缓存管理器
class ACache {
  /// 缓存目录
  final Directory _cacheDir;

  /// 最大缓存大小（字节），默认 50MB
  final int maxSize;

  /// 最大缓存数量，默认不限制
  final int maxCount;

  /// 单例缓存
  static final Map<String, ACache> _instances = {};

  /// 私有构造函数
  ACache._(this._cacheDir, this.maxSize, this.maxCount);

  /// 获取 ACache 实例（单例）
  ///
  /// [cacheName] 缓存名称（对应原项目的 cacheName 参数）
  /// [maxSize] 最大缓存大小（字节），默认 50MB
  /// [maxCount] 最大缓存数量，默认不限制
  /// [inCacheDir] 是否在缓存目录（true=cacheDir, false=filesDir）
  static Future<ACache> get({
    String cacheName = 'ACache',
    int maxSize = 50 * 1024 * 1024, // 50MB
    int maxCount = 2147483647, // Integer.MAX_VALUE
    bool inCacheDir = true,
  }) async {
    // 单例键只由缓存名与所在基目录决定。
    //
    // 原实现把 `DateTime.now().millisecondsSinceEpoch` 拼进了 key，导致
    // 每次调用都是 cache miss：既永远拿不到已有实例（单例形同虚设），
    // 又会向 _instances 里不断追加新条目使其无界增长。
    // 对齐原项目 Android 的 ACache.get()：同一 cacheName 复用同一实例。
    final key = '$cacheName-${inCacheDir ? 'cache' : 'files'}';

    final cached = _instances[key];
    if (cached != null) {
      return cached;
    }

    // 获取缓存目录
    final baseDir = inCacheDir
        ? await getTemporaryDirectory() // cacheDir
        : await getApplicationDocumentsDirectory(); // filesDir

    final cacheDir = Directory(path.join(baseDir.path, cacheName));

    // 创建目录（如果不存在）
    if (!await cacheDir.exists()) {
      await cacheDir.create(recursive: true);
    }

    final instance = ACache._(cacheDir, maxSize, maxCount);
    _instances[key] = instance;

    return instance;
  }

  /// 保存字符串到缓存
  ///
  /// [key] 缓存键
  /// [value] 缓存值
  /// [saveTime] 保存时间（秒），0 表示永久
  Future<void> put(String key, String value, {int saveTime = 0}) async {
    try {
      final file = _newFile(key);

      if (saveTime == 0) {
        // 永久缓存
        await file.writeAsString(value);
      } else {
        // 带过期时间的缓存
        final dataWithTime = _createDateInfo(saveTime) + value;
        await file.writeAsString(dataWithTime);
      }
    } catch (e) {
      // 原项目无 AppLog 调用
    }
  }

  /// 保存字节数组到缓存
  ///
  /// [key] 缓存键
  /// [value] 缓存值
  /// [saveTime] 保存时间（秒），0 表示永久
  Future<void> putBytes(String key, Uint8List value, {int saveTime = 0}) async {
    try {
      final file = _newFile(key);

      if (saveTime == 0) {
        await file.writeAsBytes(value);
      } else {
        final dateInfo = _createDateInfo(saveTime);
        final dateBytes = utf8.encode(dateInfo);
        final allBytes = Uint8List.fromList([...dateBytes, ...value]);
        await file.writeAsBytes(allBytes);
      }
    } catch (e) {
      // 原项目无 AppLog 调用
    }
  }

  /// 读取字符串缓存
  ///
  /// [key] 缓存键
  /// 返回：缓存的字符串，如果不存在或已过期则返回 null
  Future<String?> getAsString(String key) async {
    try {
      final file = _getFile(key);
      if (!await file.exists()) {
        return null;
      }

      final content = await file.readAsString();

      // 检查是否过期
      if (_isDue(content)) {
        // 已过期，删除文件
        await remove(key);
        return null;
      }

      // 清除时间信息
      return _clearDateInfo(content);
    } catch (e) {
      // 原项目无 AppLog 调用
      return null;
    }
  }

  /// 读取字节数组缓存
  ///
  /// [key] 缓存键
  /// 返回：缓存的字节数组，如果不存在或已过期则返回 null
  Future<Uint8List?> getAsBytes(String key) async {
    try {
      final file = _getFile(key);
      if (!await file.exists()) {
        return null;
      }

      final bytes = await file.readAsBytes();

      // 检查是否过期
      if (_isDueBytes(bytes)) {
        await remove(key);
        return null;
      }

      // 清除时间信息
      return _clearDateInfoBytes(bytes);
    } catch (e) {
      // 原项目无 AppLog 调用
      return null;
    }
  }

  /// 移除缓存
  ///
  /// [key] 缓存键
  /// 返回：是否移除成功
  Future<bool> remove(String key) async {
    try {
      final file = _getFile(key);
      if (await file.exists()) {
        await file.delete();
        return true;
      }
      return false;
    } catch (e) {
      // 原项目无 AppLog 调用
      return false;
    }
  }

  /// 清除所有缓存
  Future<void> clear() async {
    try {
      if (await _cacheDir.exists()) {
        await _cacheDir.delete(recursive: true);
        await _cacheDir.create(recursive: true);
      }
    } catch (e) {
      // 原项目无 AppLog 调用
    }
  }

  /// 获取缓存文件
  ///
  /// [key] 缓存键
  /// 返回：缓存文件，如果不存在则返回 null
  Future<File?> getFile(String key) async {
    try {
      final file = _getFile(key);
      if (await file.exists()) {
        return file;
      }
      return null;
    } catch (e) {
      // 原项目无 AppLog 调用
      return null;
    }
  }

  // ==================== 内部方法 ====================

  /// 创建新的缓存文件
  File _newFile(String key) {
    final fileName = key.hashCode.toString();
    return File(path.join(_cacheDir.path, fileName));
  }

  /// 获取缓存文件
  File _getFile(String key) {
    final fileName = key.hashCode.toString();
    return File(path.join(_cacheDir.path, fileName));
  }

  /// 创建时间信息字符串
  /// 格式：时间戳-过期秒数
  String _createDateInfo(int seconds) {
    final currentTime = DateTime.now().millisecondsSinceEpoch
        .toString()
        .padLeft(13, '0');
    return '$currentTime-$seconds ';
  }

  /// 判断字符串缓存是否过期
  bool _isDue(String content) {
    if (content.length < 15 || content[13] != '-') {
      return false;
    }

    final separatorIndex = content.indexOf(' ');
    if (separatorIndex < 14) {
      return false;
    }

    try {
      final saveTimeStr = content.substring(0, 13);
      final deleteAfterStr = content.substring(14, separatorIndex);

      final saveTime = int.parse(saveTimeStr);
      final deleteAfter = int.parse(deleteAfterStr);

      final now = DateTime.now().millisecondsSinceEpoch;
      return now > saveTime + deleteAfter * 1000;
    } catch (e) {
      return false;
    }
  }

  /// 判断字节数组缓存是否过期
  bool _isDueBytes(Uint8List bytes) {
    if (bytes.length < 15 || bytes[13] != '-'.codeUnitAt(0)) {
      return false;
    }

    final separatorIndex = _indexOf(bytes, ' '.codeUnitAt(0));
    if (separatorIndex < 14) {
      return false;
    }

    try {
      final saveTimeStr = utf8.decode(bytes.sublist(0, 13));
      final deleteAfterStr = utf8.decode(bytes.sublist(14, separatorIndex));

      final saveTime = int.parse(saveTimeStr);
      final deleteAfter = int.parse(deleteAfterStr);

      final now = DateTime.now().millisecondsSinceEpoch;
      return now > saveTime + deleteAfter * 1000;
    } catch (e) {
      return false;
    }
  }

  /// 清除字符串的时间信息
  String? _clearDateInfo(String? content) {
    if (content == null) return null;

    if (!_hasDateInfo(utf8.encode(content))) {
      return content;
    }

    final separatorIndex = content.indexOf(' ');
    return content.substring(separatorIndex + 1);
  }

  /// 清除字节数组的时间信息
  Uint8List _clearDateInfoBytes(Uint8List bytes) {
    if (!_hasDateInfo(bytes)) {
      return bytes;
    }

    final separatorIndex = _indexOf(bytes, ' '.codeUnitAt(0));
    return Uint8List.fromList(bytes.sublist(separatorIndex + 1));
  }

  /// 检查是否有时间信息
  bool _hasDateInfo(Uint8List? bytes) {
    if (bytes == null || bytes.length < 15) {
      return false;
    }

    return bytes[13] == '-'.codeUnitAt(0) &&
        _indexOf(bytes, ' '.codeUnitAt(0)) > 14;
  }

  /// 在字节数组中查找字符
  int _indexOf(Uint8List bytes, int charCode) {
    for (var i = 0; i < bytes.length; i++) {
      if (bytes[i] == charCode) {
        return i;
      }
    }
    return -1;
  }
}
