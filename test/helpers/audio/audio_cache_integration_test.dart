import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 音频缓存子系统阶段 A/B/C 接线护栏
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('缓存命中接入播放链路，且本地路径跳过书源 Header 解析', () {
    final play = read('lib/view_models/audio_play.dart');
    final start = play.indexOf('Future<void> _loadPlayUrl()');
    final body = play.substring(start, start + 2000);
    expect(body.contains('AudioCacheManager.getCachedAudio('), isTrue);
    expect(body.contains('cached.filePath'), isTrue);

    final service = read('lib/services/audio_play_service.dart');
    final s = service.indexOf('Future<Map<String, String>?> _resolveMediaItem(');
    expect(
      service.substring(s, s + 500).contains("startsWith('http://')"),
      isTrue,
    );
  });

  test('播放页有缓存/清除本章入口与处理器', () {
    final src = read('lib/ui/book/audio/audio_play_activity.dart');
    expect(src.contains("value: 'cache_chapter'"), isTrue);
    expect(src.contains("value: 'clear_chapter_cache'"), isTrue);
    expect(src.contains('AudioCacheManager.cacheChapter('), isTrue);
    expect(src.contains('AudioCacheManager.removeCachedChapter('), isTrue);
  });

  test('文件状态机：.part 原子发布 + .complete 元数据 + 旧版本清理', () {
    final src = read('lib/helpers/audio/audio_cache_manager.dart');
    final start = src.indexOf('static Future<String> cacheChapter(');
    final body = src.substring(start);
    expect(body.contains('tmp_\${key.value}_\$revision.part'), isTrue);
    expect(body.contains('part.rename(target.path)'), isTrue);
    expect(body.contains('AudioCachePolicy.encodeMetadata(playUrl)'), isTrue);
    expect(body.contains('AudioCacheKey.parse'), isFalse);
    // 同 key 旧版本清理
    expect(body.contains('parsed.key != key'), isTrue);
  });

  test('4 个音频缓存文案在 8 语言齐备', () {
    const keys = [
      'audio_cache_current_chapter',
      'audio_cache_clear_current_chapter',
      'audio_cache_current_chapter_cleared',
      'audio_cache_current_chapter_not_found',
    ];
    for (final locale in ['zh', 'zh_TW', 'zh_HK', 'en', 'es', 'ja', 'pt', 'vi']) {
      final data = jsonDecode(
        File('assets/i18n/$locale.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      for (final key in keys) {
        expect(data[key], isA<String>(), reason: '$locale/$key');
      }
    }
  });
}
