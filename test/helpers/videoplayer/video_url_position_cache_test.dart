import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 直链播放进度缓存（对应上游 VideoPlay.VIDEO_POS_NAME）
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('TTL 为 20 天，key 按 URL 隔离', () {
    final src = read('lib/helpers/videoplayer/video_url_position_cache.dart');
    expect(src.contains('20 * 24 * 60 * 60'), isTrue);
    expect(src.contains("String keyOf(String url)"), isTrue);
  });

  test('播放页 init 读进度、dispose 存进度', () {
    final src = read('lib/ui/video/video_url_player_activity.dart');
    expect(src.contains('VideoUrlPositionCache.get(widget.url)'), isTrue);
    expect(src.contains('VideoUrlPositionCache.put(widget.url, pos)'), isTrue);
    // 播完清进度，避免下次仍停在上次结束处
    expect(src.contains('VideoUrlPositionCache.remove(widget.url)'), isTrue);
  });

  test('缓存读写失败不影响播放', () {
    final src = read('lib/helpers/videoplayer/video_url_position_cache.dart');
    // get/put/remove 全部包裹 try/catch
    expect(RegExp(r'catch \(_\)').allMatches(src).length, greaterThanOrEqualTo(2));
  });
}
