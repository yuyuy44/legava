/// 视频分卷 / 选集逻辑 - 对应原项目 model/VideoPlay.kt 的
/// `volumes` / `durVolumeIndex` / `chapterInVolumeIndex` / `upEpisodes()`
///
/// 上游把「卷章节」（`BookChapter.isVolume`）当作线路/季数，
/// 每卷下挂若干集（episodes）：
///
/// ```
/// toc = [卷1, 集1, 集2, 卷2, 集3, ...]
/// volumes = [卷1, 卷2]                     // isVolume == true
/// episodes(0) = [集1, 集2]                 // 卷1 与 卷2 之间
/// episodes(1) = [集3, ...]                 // 卷2 之后
/// ```
///
/// 没有卷章节时（绝大多数书），整本 toc 就是一集列表。
/// 这里做成纯函数，便于单测（UI 只负责渲染）。
library;

import '../../data/entities/book_chapter.dart';

/// 视频选集/分卷计算
class VideoEpisodes {
  const VideoEpisodes._();

  /// 卷章节列表（对应上游 `VideoPlay.volumes`）
  static List<BookChapter> buildVolumes(List<BookChapter> toc) {
    return toc.where((chapter) => chapter.isVolume).toList();
  }

  /// 某一卷下的集列表（对应上游 `upEpisodes()`）
  ///
  /// - [volumes] 为空：整本 toc（过滤掉卷标记本身）
  /// - [volumeIndex] 越界时收敛到 0
  static List<BookChapter> episodesOf(
    List<BookChapter> toc,
    List<BookChapter> volumes,
    int volumeIndex,
  ) {
    if (volumes.isEmpty) {
      return toc.where((chapter) => !chapter.isVolume).toList();
    }
    final index = volumeIndex.clamp(0, volumes.length - 1);
    final start = toc.indexOf(volumes[index]);
    final end = index + 1 < volumes.length
        ? toc.indexOf(volumes[index + 1])
        : toc.length;
    if (start < 0) return const [];
    return toc
        .sublist(start + 1, end.clamp(start + 1, toc.length))
        .where((chapter) => !chapter.isVolume)
        .toList();
  }

  /// 定位某集属于第几卷、卷内第几集（对应上游
  /// `durVolumeIndex` / `chapterInVolumeIndex`）
  ///
  /// 找不到时返回 `(0, 0)`（与上游「落到第一卷第一集」一致）。
  static ({int volumeIndex, int episodeIndex}) locate(
    List<BookChapter> toc,
    List<BookChapter> volumes, {
    String? chapterUrl,
    int? chapterIndex,
  }) {
    // 没有卷：卷内下标 == toc 中非卷章节的下标
    if (volumes.isEmpty) {
      final episodes = episodesOf(toc, volumes, 0);
      final index = _indexIn(episodes, chapterUrl, chapterIndex);
      return (volumeIndex: 0, episodeIndex: index < 0 ? 0 : index);
    }

    for (var v = 0; v < volumes.length; v++) {
      final episodes = episodesOf(toc, volumes, v);
      final index = _indexIn(episodes, chapterUrl, chapterIndex);
      if (index >= 0) return (volumeIndex: v, episodeIndex: index);
    }
    return (volumeIndex: 0, episodeIndex: 0);
  }

  static int _indexIn(
    List<BookChapter> episodes,
    String? chapterUrl,
    int? chapterIndex,
  ) {
    if (chapterUrl != null) {
      final byUrl = episodes.indexWhere((c) => c.url == chapterUrl);
      if (byUrl >= 0) return byUrl;
    }
    if (chapterIndex != null) {
      final byIndex = episodes.indexWhere((c) => c.index == chapterIndex);
      if (byIndex >= 0) return byIndex;
    }
    return -1;
  }
}
