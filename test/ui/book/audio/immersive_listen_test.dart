import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/ui/book/audio/immersive_listen_page.dart';

void main() {
  test('LRC 歌词解析并按时间排序', () {
    final lines = parseImmersiveLyrics(
      '[00:01.50]第一句\n[00:03]第二句\n[01:02.25]第三句\n纯文本行',
    );
    expect(lines.length, 3);
    expect(lines.map((e) => e.positionMs), <int>[1500, 3000, 62250]);
    expect(lines.map((e) => e.text), <String>['第一句', '第二句', '第三句']);
  });

  test('无时间戳返回空列表', () {
    expect(parseImmersiveLyrics('没有时间轴的歌词'), isEmpty);
  });

  test('质感视效与封面旋转默认开启且可关闭', () {
    final src = File('lib/helpers/config/app_config.dart').readAsStringSync();
    expect(
      src.contains('prefs.getBool(PreferKey.qualityVisual) ?? true'),
      isTrue,
    );
    expect(
      src.contains('prefs.getBool(PreferKey.coverRotation) ?? true'),
      isTrue,
    );
    final audio = File('lib/ui/book/audio/audio_play_activity.dart')
        .readAsStringSync();
    expect(audio.contains('ImmersiveListenPage'), isTrue);
    expect(audio.contains('RotatingCover'), isTrue);
  });
}
