import 'dart:io';

import '../../data/entities/book_source.dart';
import '../../models/analyze_rule/analyze_url.dart';
import '../../utils/app_paths.dart';
import '../../utils/md5_utils.dart';
import '../audio/audio_cache_policy.dart';

/// 视频文件缓存（对应上游 ExoPlayerHelper 的 SimpleCache + LRU）
///
/// 上游用 Media3 SimpleCache 做边播边缓存，Flutter 端 media_kit 无磁盘缓存
/// 接口。这里对齐**可缓存的 progressive 文件**（MP4/M4A/WebM 等）场景：
/// 流式下载到本地 + 内容寻址命名 + `.complete` 标记 + LRU 淘汰；
/// 命中后用 `file://` 直接交给 VideoPlayerController 播放。
/// HLS/DASH（m3u8/mpd）是分段流，不能当整文件缓存，明确拒绝。
class VideoCacheManager {
  VideoCacheManager._();

  /// 最大缓存 200MB（视频比音频大）
  static const int maxCacheSize = 200 * 1024 * 1024;
  static const String _folder = 'videoCache';

  /// 缓存目录（走 AppPaths 统一子目录）
  static Future<String> _dir() => AppPaths.ensureSub(_folder);

  /// 缓存文件名（内容寻址：URL MD5 + 扩展名）
  static String fileNameOf(String url, String extension) =>
      '${MD5Utils.md5Encode16(url)}.$extension';

  /// 查询已缓存文件
  static Future<File?> getCachedFile(String url) async {
    final dir = await _dir();
    final entity = Directory(dir);
    if (!await entity.exists()) return null;
    await for (final file in entity.list()) {
      if (file is! File) continue;
      final name = file.uri.pathSegments.last;
      if (!name.endsWith('.complete')) continue;
      final dataName = name.substring(0, name.length - '.complete'.length);
      if (!dataName.startsWith(MD5Utils.md5Encode16(url))) continue;
      final data = File('$dir/$dataName');
      if (!await data.exists()) continue;
      final stat = await data.stat();
      if (!AudioCachePolicy.isCompleteFile(stat.size, null)) continue;
      return data;
    }
    return null;
  }

  /// 流式下载并缓存，返回本地文件路径
  static Future<String> cacheVideo({
    required String url,
    required BookSource source,
    String extension = 'mp4',
    void Function(int received, int? total)? onProgress,
  }) async {
    if (!AudioCachePolicy.isCacheablePlayUrl(url)) {
      throw StateError('视频地址不可缓存（HLS/分段流不支持）');
    }
    final dir = await _dir();
    final name = fileNameOf(url, extension);
    final target = File('$dir/$name');
    final marker = File('$dir/$name.complete');
    if (await target.exists() && await marker.exists()) return target.path;

    final part = File('$dir/$name.part');
    final analyzeUrl = AnalyzeUrl(
      mUrl: url,
      baseUrl: source.bookSourceUrl,
      source: source,
    );
    final written = await analyzeUrl.downloadToFile(
      part.path,
      onProgress: onProgress,
    );
    if (!AudioCachePolicy.isCompleteFile(written, null)) {
      await part.delete();
      throw StateError('视频缓存写入不完整');
    }
    if (await target.exists()) await target.delete();
    await part.rename(target.path);
    await marker.writeAsString(AudioCachePolicy.encodeMetadata(url));
    await _evictIfNeeded(dir, keep: target.path);
    return target.path;
  }

  /// 清除某 URL 缓存
  static Future<bool> remove(String url) async {
    final dir = await _dir();
    final prefix = MD5Utils.md5Encode16(url);
    var removed = false;
    await for (final file in Directory(dir).list()) {
      if (file is! File) continue;
      final name = file.uri.pathSegments.last;
      if (!name.startsWith(prefix)) continue;
      await file.delete();
      removed = true;
    }
    return removed;
  }

  /// 清空全部
  static Future<void> clearAll() async {
    final dir = await _dir();
    final d = Directory(dir);
    if (await d.exists()) {
      await for (final file in d.list()) {
        if (file is File) await file.delete();
      }
    }
  }

  /// 当前缓存总大小
  static Future<int> getCacheSize() async {
    final dir = await _dir();
    var total = 0;
    await for (final file in Directory(dir).list()) {
      if (file is File) total += await file.length();
    }
    return total;
  }

  /// 超过上限时按修改时间 LRU 淘汰，保留本次刚写入的文件
  static Future<void> _evictIfNeeded(String dir, {String? keep}) async {
    var total = await getCacheSize();
    if (total <= maxCacheSize) return;
    final files = <File>[];
    await for (final file in Directory(dir).list()) {
      if (file is File && file.path != keep) files.add(file);
    }
    final stats = <File, DateTime>{};
    for (final file in files) {
      stats[file] = (await file.stat()).modified;
    }
    files.sort((a, b) => stats[a]!.compareTo(stats[b]!));
    for (final file in files) {
      if (total <= maxCacheSize * 0.8) break;
      final size = await file.length();
      await file.delete();
      // 同步删除 .complete 标记
      final marker = File('${file.path}.complete');
      if (await marker.exists()) await marker.delete();
      total -= size;
    }
  }
}
