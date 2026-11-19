import '../../utils/a_cache.dart';

/// 直链播放进度缓存（对应上游 VideoPlay.VIDEO_POS_NAME + CacheManager）
///
/// 上游按播放 URL 保存进度 20 天，同一 URL 再进自动 seek，退出即存。
/// 本端用 ACache（同样支持 TTL），不依赖书籍进度表——直链播放没有 Book。
class VideoUrlPositionCache {
  VideoUrlPositionCache._();

  static const String _cacheName = 'videoPosition';
  static const String _keyPrefix = 'videoPos_';
  /// 上游 VideoPlay.POS_CACHE_TIME = 20 天（秒）
  static const int ttlSeconds = 20 * 24 * 60 * 60;

  static Future<ACache> get _cache => ACache.get(cacheName: _cacheName);

  static String keyOf(String url) => '$_keyPrefix$url';

  /// 读取秒数；过期/损坏返回 null（对应上游 getFromCache 超时即失效）
  static Future<int?> get(String url) async {
    try {
      final raw = await (await _cache).getAsString(keyOf(url));
      if (raw == null || raw.trim().isEmpty) return null;
      final value = int.tryParse(raw.trim());
      return (value != null && value >= 0) ? value : null;
    } catch (_) {
      return null;
    }
  }

  /// 保存秒数（0 也保存，表示"从头看过"）；TTL 20 天
  static Future<void> put(String url, int seconds) async {
    if (seconds < 0) return;
    try {
      await (await _cache).put(
        keyOf(url),
        seconds.toString(),
        saveTime: ttlSeconds,
      );
    } catch (_) {
      // 进度缓存失败不影响播放
    }
  }

  /// 删除某 URL 的进度（播完/失效时）
  static Future<void> remove(String url) async {
    try {
      await (await _cache).remove(keyOf(url));
    } catch (_) {}
  }
}
