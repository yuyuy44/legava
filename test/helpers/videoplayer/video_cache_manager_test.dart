import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 视频缓存重设计护栏
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('内容寻址命名 + .complete 标记 + LRU 上限', () {
    final src = read('lib/helpers/videoplayer/video_cache_manager.dart');
    expect(src.contains('static const int maxCacheSize = 200'), isTrue);
    expect(src.contains('MD5Utils.md5Encode16(url)'), isTrue);
    expect(src.contains('static String fileNameOf('), isTrue);
    expect(src.contains("'.complete'"), isTrue);
    expect(src.contains('_evictIfNeeded('), isTrue);
    expect(src.contains("maxCacheSize * 0.8"), isTrue);
  });

  test('流式下载替掉整包写入，拒绝 HLS/分段流', () {
    final src = read('lib/helpers/videoplayer/video_cache_manager.dart');
    expect(src.contains('analyzeUrl.downloadToFile('), isTrue);
    expect(src.contains('Uint8List'), isFalse);
    expect(src.contains('isCacheablePlayUrl(url)'), isTrue);
  });

  test('播放页命中缓存走 file://，外开/复制保留网络地址', () {
    final src = read('lib/ui/video/video_player_activity.dart');
    expect(src.contains('VideoCacheManager.getCachedFile(info.url)'), isTrue);
    expect(src.contains("'file://\${cached.path}'"), isTrue);
    expect(src.contains('_resolvedPlayUrl = info.url'), isTrue);
  });

  test('播放页有缓存/清除菜单与处理器', () {
    final src = read('lib/ui/video/video_player_activity.dart');
    expect(src.contains("value: 'cache_video'"), isTrue);
    expect(src.contains("value: 'clear_video_cache'"), isTrue);
    expect(src.contains('VideoCacheManager.cacheVideo('), isTrue);
    expect(src.contains('VideoCacheManager.remove('), isTrue);
  });

  test('3 个视频缓存文案在 8 语言齐备', () {
    for (final key in [
      'video_cache_current',
      'video_cache_cleared',
      'video_cache_not_found',
    ]) {
      for (final locale in [
        'zh', 'zh_TW', 'zh_HK', 'en', 'es', 'ja', 'pt', 'vi',
      ]) {
        final data = jsonDecode(
          File('assets/i18n/$locale.json').readAsStringSync(),
        ) as Map<String, dynamic>;
        expect(data[key], isA<String>(), reason: '$locale/$key');
      }
    }
  });
}
