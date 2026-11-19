import '../../constants/app_log.dart';
import '../../data/entities/book.dart';
import '../../data/entities/book_chapter.dart';
import '../../data/entities/book_source.dart';
import '../../helpers/audio/audio_cache_key.dart';
import '../../helpers/audio/audio_cache_manager.dart';
import '../../helpers/audio/audio_cache_policy.dart';

/// 批量音频缓存任务（对应上游 AudioCacheService.CacheTask）
class AudioCacheTask {
  const AudioCacheTask({
    required this.book,
    required this.source,
    required this.startIndex,
    required this.endIndex,
  });

  final Book book;
  final BookSource source;
  final int startIndex;
  final int endIndex;
}

/// 批量缓存进度（对应上游通知栏进度）
class AudioCacheProgress {
  const AudioCacheProgress({
    required this.done,
    required this.total,
    required this.failed,
  });

  final int done;
  final int total;
  final int failed;
}

/// 音频批量缓存队列（对应上游 AudioCacheService 的纯业务部分）
///
/// 不做 Android 前台服务/通知——进度通过回调暴露给调用方 UI。
/// 串行执行、去重、取消令牌（页面退出即取消）。
class AudioCacheService {
  AudioCacheService._();

  static final AudioCacheService instance = AudioCacheService._();

  bool _running = false;
  bool _cancelled = false;

  bool get isRunning => _running;

  /// 取消当前队列（对应上游 IntentAction.stop）
  void cancel() => _cancelled = true;

  /// 加入一个范围任务并串行执行（对应上游 processTask）
  ///
  /// [getChapters] 由调用方提供章节列表（可在目录为空时联网补齐）。
  Future<AudioCacheProgress> start(
    AudioCacheTask task, {
    required Future<List<BookChapter>> Function() getChapters,
    void Function(AudioCacheProgress progress, int chapterIndex)? onProgress,
  }) async {
    if (_running) {
      throw StateError('音频缓存队列已在运行');
    }
    _running = true;
    _cancelled = false;
    var done = 0;
    var failed = 0;
    try {
      final chapters = await getChapters();
      if (_cancelled) return const AudioCacheProgress(done: 0, total: 0, failed: 0);

      final range = AudioCachePolicy.normalizeRange(
        task.startIndex,
        task.endIndex,
        chapters.length,
      );
      if (range == null) {
        return const AudioCacheProgress(done: 0, total: 0, failed: 0);
      }

      // 预加载已缓存 key，避免重复下载（对应上游 cachedKeys）
      final cachedKeys = await AudioCacheManager.listCachedChapterKeys(
        task.book.bookUrl,
      );

      for (final index in range) {
        if (_cancelled) break;
        final chapter = chapters[index];
        if (chapter.isVolume) continue;
        final key = AudioCacheKey.from(chapter);
        if (cachedKeys.contains(key)) {
          done++;
          onProgress?.call(
            AudioCacheProgress(done: done, total: range.length, failed: failed),
            index,
          );
          continue;
        }
        try {
          await AudioCacheManager.cacheChapter(
            task.source,
            task.book,
            chapter,
          );
          cachedKeys.add(key);
          done++;
        } catch (e) {
          failed++;
          AppLog().put('音频缓存失败: ${chapter.title}', error: e);
        }
        onProgress?.call(
          AudioCacheProgress(done: done, total: range.length, failed: failed),
          index,
        );
      }
      return AudioCacheProgress(done: done, total: range.length, failed: failed);
    } finally {
      _running = false;
    }
  }
}
