import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/ui/video/video_interaction.dart';

void main() {
  group('videoSeekByStep（让 seekStepMs 真正生效）', () {
    test('快进/快退按配置步长，并钳制在 0..duration', () {
      const d = Duration(seconds: 10);
      expect(
        videoSeekByStep(const Duration(seconds: 1), d, 500, 1),
        const Duration(milliseconds: 1500),
      );
      expect(
        videoSeekByStep(const Duration(seconds: 1), d, 500, -1),
        const Duration(milliseconds: 500),
      );
      expect(
        videoSeekByStep(Duration.zero, d, 500, -1),
        Duration.zero,
      );
      expect(
        videoSeekByStep(const Duration(seconds: 9), d, 5000, 1),
        d,
      );
    });

    test('direction.sign 保证传入 ±2 也只走一步', () {
      expect(
        videoSeekByStep(const Duration(seconds: 1), const Duration(seconds: 10), 500, 2),
        const Duration(milliseconds: 1500),
      );
    });
  });

  test('两个播放器都接了步长按钮，且受配置/手势开关约束', () {
    for (final path in [
      'lib/ui/video/video_player_activity.dart',
      'lib/ui/video/video_url_player_activity.dart',
    ]) {
      final source = File(path).readAsStringSync();
      expect(source.contains('_config.seekStepMs'), isTrue, reason: path);
      expect(source.contains('_seekByStep(-1)'), isTrue, reason: path);
      expect(source.contains('_seekByStep(1)'), isTrue, reason: path);
      expect(source.contains('Icons.replay'), isTrue, reason: path);
      expect(source.contains('Icons.forward'), isTrue, reason: path);
    }
  });

  test('快进/快退文案 8 语言齐备', () {
    for (final lang in ['zh', 'en', 'zh_TW', 'zh_HK', 'ja', 'pt', 'es', 'vi']) {
      final json = File('assets/i18n/$lang.json').readAsStringSync();
      expect(json.contains('"seek_back"'), isTrue, reason: '$lang 缺 seek_back');
      expect(json.contains('"seek_forward"'), isTrue, reason: '$lang 缺 seek_forward');
    }
  });
}
