import 'dart:io';

import '../../constants/app_log.dart';
import '../../helpers/config/app_config.dart';
import '../../data/entities/book.dart';
import '../../data/entities/book_chapter.dart';
import '../../data/entities/book_source.dart';
import '../../models/analyze_rule/analyze_url.dart';
import '../../utils/app_paths.dart';
import '../../utils/md5_utils.dart';
import '../../view_models/web_book.dart';
import 'audio_cache_key.dart';
import 'audio_cache_policy.dart';

/// 已缓存音频（对应上游 CachedAudio）
class CachedAudio {
  const CachedAudio({required this.filePath, required this.playUrl});

  final String filePath;
  final String playUrl;
}

/// 音频缓存管理器（对应上游 AudioCacheManager）
///
/// 本端无 Android SAF treeUri，缓存根目录固定在 [AppPaths] 下的
/// `audioCache/LegadoAudioCache/book_<md5>/`。状态完全由文件系统推导：
/// 数据文件 + 同名 `.complete`（含 playUrl 校验），无数据库。
class AudioCacheManager {
  AudioCacheManager._();

  static const String _rootFolder = 'audioCache';
  static const String _userFolder = 'LegadoAudioCache';
  static const Duration _stalePartialAge = Duration(hours: 1);

  /// 缓存根目录：优先使用用户选择的跨平台目录，否则回退 AppPaths 内部目录
  static Future<String> get root async {
    final custom = AppConfig.instance.audioCacheFolder;
    if (custom != null && custom.isNotEmpty) {
      try {
        final dir = Directory(custom);
        if (!await dir.exists()) await dir.create(recursive: true);
        return dir.path;
      } catch (e) {
        AppLog().put('自定义音频缓存目录不可用: $custom', error: e);
      }
    }
    return AppPaths.ensureSub(_rootFolder);
  }

  /// 章节所在书籍目录
  static Future<String> bookFolder(String bookUrl) async {
    final dir =
        '${await root}/$_userFolder/book_${MD5Utils.md5Encode16(bookUrl)}';
    await Directory(dir).create(recursive: true);
    return dir;
  }

  /// 目录是否可用（本端退化为可创建且可写）
  static Future<bool> isCacheDirAvailable() async {
    try {
      final dir = await root;
      await Directory(dir).create(recursive: true);
      return true;
    } catch (e) {
      AppLog().put('音频缓存目录不可用', error: e);
      return false;
    }
  }

  /// 查询章节是否已缓存，命中返回本地文件与原始 playUrl
  static Future<CachedAudio?> getCachedAudio(
    String bookUrl,
    BookChapter chapter,
  ) async {
    final folder = await bookFolder(bookUrl);
    if (!await Directory(folder).exists()) return null;
    final key = AudioCacheKey.from(chapter);
    await for (final entity in Directory(folder).list()) {
      if (entity is! File) continue;
      final parsed = AudioCachePolicy.parseFileName(
        entity.uri.pathSegments.last,
      );
      if (parsed == null || parsed.key != key) continue;
      final marker = File('${entity.path}.complete');
      if (!await marker.exists()) continue;
      final stat = await entity.stat();
      if (!AudioCachePolicy.isCompleteFile(stat.size, null)) continue;
      // 元数据自校验：版本/MD5 必须与其中记录的 playUrl 一致
      final playUrl = await readMetadata(entity);
      if (playUrl == null || playUrl.isEmpty) continue;
      final verified = AudioCachePolicy.decodeMetadata(
        await marker.readAsString(),
        expectedPlayUrl: playUrl,
      );
      if (verified == null) continue;
      return CachedAudio(filePath: entity.path, playUrl: verified);
    }
    return null;
  }

  /// 校验某个缓存文件的元数据（供 getCachedAudio 精确比对）
  static Future<String?> readMetadata(File dataFile) async {
    final marker = File('${dataFile.path}.complete');
    if (!await marker.exists()) return null;
    try {
      final text = await marker.readAsString();
      final parts = text.split('\n');
      if (parts.length < 3 || parts[0] != '1') return null;
      return parts.sublist(2).join('\n');
    } catch (_) {
      return null;
    }
  }

  /// 列出已缓存章节 key（供目录页标记）
  static Future<Set<AudioCacheKey>> listCachedChapterKeys(
    String bookUrl,
  ) async {
    final result = <AudioCacheKey>{};
    final folder = await bookFolder(bookUrl);
    if (!await Directory(folder).exists()) return result;
    await for (final entity in Directory(folder).list()) {
      if (entity is! File) continue;
      final name = entity.uri.pathSegments.last;
      final parsed = AudioCachePolicy.parseFileName(name);
      if (parsed == null) continue;
      if (!await File('${entity.path}.complete').exists()) continue;
      final stat = await entity.stat();
      if (!AudioCachePolicy.isCompleteFile(stat.size, null)) continue;
      result.add(parsed.key);
    }
    return result;
  }

  /// 清除某章节缓存（数据与标记）
  static Future<bool> removeCachedChapter(
    String bookUrl,
    BookChapter chapter,
  ) async {
    final folder = await bookFolder(bookUrl);
    if (!await Directory(folder).exists()) return false;
    final key = AudioCacheKey.from(chapter);
    var removed = false;
    await for (final entity in Directory(folder).list()) {
      if (entity is! File) continue;
      final name = entity.uri.pathSegments.last;
      final parsed = AudioCachePolicy.parseFileName(name);
      if (parsed == null || parsed.key != key) continue;
      final marker = File('${entity.path}.complete');
      if (await marker.exists()) await marker.delete();
      await entity.delete();
      removed = true;
    }
    return removed;
  }

  /// 清理超过 1 小时的 .part 残片
  static Future<void> cleanStalePartials(String bookUrl) async {
    final folder = await bookFolder(bookUrl);
    if (!await Directory(folder).exists()) return;
    final cutoff = DateTime.now().subtract(_stalePartialAge);
    await for (final entity in Directory(folder).list()) {
      if (entity is! File) continue;
      if (!entity.uri.pathSegments.last.endsWith('.part')) continue;
      try {
        final stat = await entity.stat();
        if (stat.modified.isBefore(cutoff)) await entity.delete();
      } catch (_) {}
    }
  }

  /// 缓存一个章节，返回本地文件路径
  ///
  /// 阶段 A/B：用 WebBook 解析播放 URL + AnalyzeUrl 取字节（整包入内存，
  /// 适合常见几 MB 音频；超长音频后续改流式）。文件状态机与上游一致：
  /// 解析 URL → 可缓存性/扩展名校验 → `.part` 落盘 → 原子 rename →
  /// `.complete` 标记（playUrl 校验）→ 删除同 key 旧版本。
  static Future<String> cacheChapter(
    BookSource source,
    Book book,
    BookChapter chapter, {
    void Function(int received, int? total)? onProgress,
  }) async {
    final playUrl = (await WebBook.getContentAwait(
      source,
      book,
      chapter,
      needSave: false,
    )).trim();
    if (!AudioCachePolicy.isCacheablePlayUrl(playUrl)) {
      throw StateError('音频地址不可缓存');
    }

    final analyzeUrl = AnalyzeUrl(
      mUrl: playUrl,
      baseUrl: source.bookSourceUrl,
      source: source,
    );
    // 扩展名：流式下载不返回 headers，用 URL 后缀推断，取不到则 mp3（多数音频源）
    final ext = AudioCachePolicy.detectExtension(playUrl: playUrl) ?? 'mp3';
    final revision = DateTime.now().microsecondsSinceEpoch
        .toRadixString(16)
        .padLeft(8, '0')
        .substring(0, 8);

    final folder = await bookFolder(book.bookUrl);
    await cleanStalePartials(book.bookUrl);
    final key = AudioCacheKey.from(chapter);
    final name = AudioCachePolicy.fileName(
      chapterIndex: chapter.index,
      key: key,
      chapterTitle: chapter.title,
      playUrl: playUrl,
      revision: revision,
      extension: ext,
    );
    final target = File('$folder/$name');
    final part = File('$folder/tmp_${key.value}_$revision.part');

    // 流式写盘：大音频不再整包进内存；downloadToFile 内部校验
    // Content-Length 并拒绝 0 字节响应。
    final written = await analyzeUrl.downloadToFile(
      part.path,
      onProgress: onProgress,
    );
    if (!AudioCachePolicy.isCompleteFile(written, null)) {
      await part.delete();
      throw StateError('音频缓存写入不完整');
    }
    if (await target.exists()) await target.delete();
    await part.rename(target.path);

    final marker = File('${target.path}.complete');
    await marker.writeAsString(AudioCachePolicy.encodeMetadata(playUrl));

    // 删除同 key 旧版本（保留本次安装的 target）
    await for (final entity in Directory(folder).list()) {
      if (entity is! File || entity.path == target.path) continue;
      final parsed = AudioCachePolicy.parseFileName(
        entity.uri.pathSegments.last,
      );
      if (parsed == null || parsed.key != key) continue;
      final oldMarker = File('${entity.path}.complete');
      if (await oldMarker.exists()) await oldMarker.delete();
      await entity.delete();
    }
    return target.path;
  }
}
