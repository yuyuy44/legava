/// 章节标题匹配（对应上游 ChapterTitleMatcher.kt）
library;

import 'content_normalizer.dart';

class ChapterTitleMatcher {
  ChapterTitleMatcher._();

  static String normalizeTitle(String title) =>
      ContentNormalizer.extractEffectiveChars(
        ContentNormalizer.fullWidthToHalfWidth(title),
      );

  /// 在章节列表中找与基准标题匹配的章节下标；找不到返回 null
  static int? findChapterIndex(
    List<String> titles,
    String benchmarkTitle, {
    bool allowContains = true,
  }) {
    final target = normalizeTitle(benchmarkTitle);
    if (target.isEmpty) return null;
    for (var i = 0; i < titles.length; i++) {
      if (normalizeTitle(titles[i]) == target) return i;
    }
    if (!allowContains) return null;
    // 常见「第X章 标题」与「第X章：标题」差异，用包含关系兜底
    for (var i = 0; i < titles.length; i++) {
      final candidate = normalizeTitle(titles[i]);
      if (candidate.isNotEmpty &&
          (candidate.contains(target) || target.contains(candidate))) {
        return i;
      }
    }
    return null;
  }
}
