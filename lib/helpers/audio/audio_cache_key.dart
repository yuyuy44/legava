import '../../data/entities/book_chapter.dart';
import '../../utils/md5_utils.dart';

/// 音频缓存键（对应上游 AudioCacheKey）
///
/// 优先用章节 URL，URL 为空才退回标题，再取 MD5 的中间 16 位。
/// 改章节 index / 标题不影响 key，只有 URL 变才换缓存。
class AudioCacheKey {
  const AudioCacheKey._(this.value);

  final String value;

  factory AudioCacheKey.from(BookChapter chapter) =>
      AudioCacheKey.fromStrings(chapter.url, chapter.title);

  factory AudioCacheKey.fromStrings(String chapterUrl, String chapterTitle) {
    final source = chapterUrl.trim().isNotEmpty
        ? chapterUrl.trim()
        : chapterTitle;
    return AudioCacheKey._(MD5Utils.md5Encode16(source));
  }

  /// 解析合法 key（16 位 hex），非法返回 null（对应上游 parse）
  static AudioCacheKey? parse(String value) {
    final lower = value.toLowerCase();
    if (!RegExp(r'^[0-9a-f]{16}$').hasMatch(lower)) return null;
    return AudioCacheKey._(lower);
  }

  @override
  bool operator ==(Object other) =>
      other is AudioCacheKey && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => value;
}
