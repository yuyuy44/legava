import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/view_models/video/video_episodes.dart';

/// 视频分卷 / 选集（对应上游 model/VideoPlay.kt 的
/// volumes / episodes / durVolumeIndex / chapterInVolumeIndex）
void main() {
  BookChapter chapter(String title, {bool isVolume = false, int index = 0}) {
    return BookChapter(
      title: title,
      url: 'url:$title',
      isVolume: isVolume,
      index: index,
    );
  }

  group('无分卷（绝大多数书）', () {
    final toc = [chapter('第1集'), chapter('第2集'), chapter('第3集')];

    test('volumes 为空，episodes 就是全部章节', () {
      expect(VideoEpisodes.buildVolumes(toc), isEmpty);
      final episodes = VideoEpisodes.episodesOf(toc, const [], 0);
      expect(episodes.map((c) => c.title), ['第1集', '第2集', '第3集']);
    });

    test('locate 按 url 定位卷内下标', () {
      final located = VideoEpisodes.locate(
        toc,
        const [],
        chapterUrl: 'url:第2集',
      );
      expect(located.volumeIndex, 0);
      expect(located.episodeIndex, 1);
    });

    test('找不到时回落到 (0,0)（与上游一致）', () {
      final located = VideoEpisodes.locate(
        toc,
        const [],
        chapterUrl: 'url:不存在',
      );
      expect(located.volumeIndex, 0);
      expect(located.episodeIndex, 0);
    });
  });

  group('有分卷（线路 / 季）', () {
    final toc = [
      chapter('线路1', isVolume: true, index: 0),
      chapter('1-1', index: 1),
      chapter('1-2', index: 2),
      chapter('线路2', isVolume: true, index: 3),
      chapter('2-1', index: 4),
    ];

    test('volumes 只含卷章节', () {
      expect(
        VideoEpisodes.buildVolumes(toc).map((c) => c.title),
        ['线路1', '线路2'],
      );
    });

    test('每卷的 episodes 是卷之间（之后）的章节', () {
      expect(
        VideoEpisodes.episodesOf(toc, VideoEpisodes.buildVolumes(toc), 0)
            .map((c) => c.title),
        ['1-1', '1-2'],
      );
      expect(
        VideoEpisodes.episodesOf(toc, VideoEpisodes.buildVolumes(toc), 1)
            .map((c) => c.title),
        ['2-1'],
      );
    });

    test('locate 能定位到第二卷', () {
      final located = VideoEpisodes.locate(
        toc,
        VideoEpisodes.buildVolumes(toc),
        chapterUrl: 'url:2-1',
      );
      expect(located.volumeIndex, 1);
      expect(located.episodeIndex, 0);
    });

    test('volumeIndex 越界时收敛到最后一卷', () {
      final episodes = VideoEpisodes.episodesOf(
        toc,
        VideoEpisodes.buildVolumes(toc),
        99,
      );
      expect(episodes.map((c) => c.title), ['2-1']);
    });
  });
}
