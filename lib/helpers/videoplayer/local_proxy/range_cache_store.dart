import 'dart:async';
import 'dart:io';

import '../../../utils/app_paths.dart';
import '../../../utils/md5_utils.dart';
import 'range_utils.dart';

/// 本地代理的磁盘 Range 缓存（对应上游 SimpleCache）
///
/// 每个 URL 一个内容寻址文件 `<md5>.data` + 元数据 `<md5>.meta`
/// （首行 total，第二行 content-type）。覆盖范围用内存区间记录；
/// 进程重启后按文件大小视作 [0, size) 已缓存（流式下载是顺序写入，成立）。
class RangeCacheStore {
  RangeCacheStore._();

  static const String _folder = 'videoProxyCache';
  static const int maxCacheSize = 200 * 1024 * 1024;

  static Future<String> get _dir => AppPaths.ensureSub(_folder);

  static Future<File> _dataFile(String url) async =>
      File('${await _dir}/${MD5Utils.md5Encode16(url)}.data');
  static Future<File> _metaFile(String url) async =>
      File('${await _dir}/${MD5Utils.md5Encode16(url)}.meta');

  /// 已缓存总长（0 表示无缓存）
  static Future<int> cachedLength(String url) async {
    final file = await _dataFile(url);
    if (!await file.exists()) return 0;
    try {
      return (await file.stat()).size;
    } catch (_) {
      return 0;
    }
  }

  /// 元数据：total（-1 未知）与 content-type
  static Future<(int, String?)> readMeta(String url) async {
    final file = await _metaFile(url);
    if (!await file.exists()) return (-1, null);
    try {
      final lines = (await file.readAsString()).split('\n');
      return (int.tryParse(lines.first) ?? -1, lines.length > 1 ? lines[1] : null);
    } catch (_) {
      return (-1, null);
    }
  }

  /// 读取指定区间流（命中时供 206 响应）
  static Future<Stream<List<int>>?> readRange(
    String url,
    ByteRange range,
  ) async {
    final file = await _dataFile(url);
    if (!await file.exists()) return null;
    final size = (await file.stat()).size;
    if (range.start >= size) return null;
    final end = range.end > size ? size : range.end;
    return file.openRead(range.start, end);
  }

  /// 追加写入字节（回源时边收边缓存）
  ///
  /// 只在顺序流式下载场景使用：从当前文件末尾追加。[total] 为回源
  /// Content-Length，写入完成后落 meta。
  static Future<void> appendBytes(
    String url,
    Stream<List<int>> bytes, {
    required int total,
    String? contentType,
  }) async {
    final data = await _dataFile(url);
    final sink = data.openWrite(mode: FileMode.append);
    try {
      await for (final chunk in bytes) {
        sink.add(chunk);
      }
    } finally {
      await sink.close();
    }
    final meta = await _metaFile(url);
    await meta.writeAsString('$total\n${contentType ?? ''}');
    unawaited(_evictIfNeeded());
  }

  /// 从指定偏移写入字节（回源 206 部分响应时按 offset 落盘）
  ///
  /// 用 RandomAccessFile 定位写入，支持乱序/稀疏区间。
  static Future<void> writeAt(
    String url,
    int offset,
    Stream<List<int>> bytes, {
    required int total,
    String? contentType,
  }) async {
    final data = await _dataFile(url);
    final raf = await data.open(mode: FileMode.writeOnly);
    try {
      await raf.setPosition(offset);
      await for (final chunk in bytes) {
        await raf.writeFrom(chunk);
      }
    } finally {
      await raf.close();
    }
    final meta = await _metaFile(url);
    final existing = await readMeta(url);
    if (existing.$1 <= 0) {
      await meta.writeAsString('$total\n${contentType ?? ''}');
    }
    unawaited(_evictIfNeeded());
  }

  /// 写满一个完整响应（回源 200 且本地无缓存）
  static Future<void> writeAll(
    String url,
    Stream<List<int>> bytes, {
    required int total,
    String? contentType,
  }) async {
    final data = await _dataFile(url);
    if (await data.exists()) await data.delete();
    await appendBytes(url, bytes, total: total, contentType: contentType);
  }

  /// 清除某 URL
  static Future<void> remove(String url) async {
    final data = await _dataFile(url);
    final meta = await _metaFile(url);
    if (await data.exists()) await data.delete();
    if (await meta.exists()) await meta.delete();
  }

  /// 清空
  static Future<void> clearAll() async {
    final d = Directory(await _dir);
    if (!await d.exists()) return;
    await for (final f in d.list()) {
      if (f is File) await f.delete();
    }
  }

  static Future<void> _evictIfNeeded() async {
    final d = Directory(await _dir);
    if (!await d.exists()) return;
    var total = 0;
    final files = <File>[];
    await for (final f in d.list()) {
      if (f is File) {
        total += (await f.stat()).size;
        files.add(f);
      }
    }
    if (total <= maxCacheSize) return;
    final stats = <File, DateTime>{};
    for (final f in files) {
      stats[f] = (await f.stat()).modified;
    }
    files.sort((a, b) => stats[a]!.compareTo(stats[b]!));
    for (final f in files) {
      if (total <= maxCacheSize * 0.8) break;
      total -= (await f.stat()).size;
      await f.delete();
      final name = f.uri.pathSegments.last;
      if (name.endsWith('.data')) {
        final meta = File(f.path.replaceFirst('.data', '.meta'));
        if (await meta.exists()) await meta.delete();
      }
    }
  }
}
