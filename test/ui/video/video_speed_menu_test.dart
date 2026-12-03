import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/ui/video/video_speed_menu.dart';

void main() {
  test('倍速档位与上游 VideoPlayer.kt 一致（8 档）', () {
    expect(
      videoSpeedOptions,
      [3.0, 2.5, 2.0, 1.5, 1.25, 1.0, 0.75, 0.5],
    );
  });

  test('档位文案：整数不带小数，小数保留', () {
    expect(videoSpeedLabel(3.0), '3X');
    expect(videoSpeedLabel(1.0), '1X');
    expect(videoSpeedLabel(1.25), '1.25X');
    expect(videoSpeedLabel(0.75), '0.75X');
  });

  test('startFull 死配置已接通：自动播放后真进全屏', () {
    final source =
        File('lib/ui/video/video_player_activity.dart').readAsStringSync();
    expect(source.contains('_config.startFull'), isTrue);
    expect(source.contains('_config.autoPlay'), isTrue);
    // 不能与默认小窗同时生效，否则启动即被 PiP 接管
    expect(
      source.contains('_config.startFull &&\n            !_config.defaultFloatWindow &&\n            !_isFullscreen'),
      isTrue,
    );
    expect(source.contains('unawaited(_toggleFullscreen())'), isTrue);
  });

  test('主页面与直链页都接了倍速按钮与选速方法', () {
    for (final path in [
      'lib/ui/video/video_player_activity.dart',
      'lib/ui/video/video_url_player_activity.dart',
    ]) {
      final source = File(path).readAsStringSync();
      expect(source.contains('showVideoSpeedMenu('), isTrue, reason: path);
      expect(source.contains('Icons.speed'), isTrue, reason: path);
      expect(source.contains('setPlaybackSpeed(speed)'), isTrue, reason: path);
      expect(source.contains("'playback_speed'"), isTrue, reason: path);
    }
  });

  test('选完有 2 秒提示（主页面复用 hint，直链页用 SnackBar）', () {
    final main = File('lib/ui/video/video_player_activity.dart').readAsStringSync();
    expect(main.contains('倍播放中'), isTrue);
    expect(main.contains('const Duration(seconds: 2)'), isTrue);

    final url = File('lib/ui/video/video_url_player_activity.dart').readAsStringSync();
    expect(url.contains('showSnackBar('), isTrue);
    expect(url.contains('const Duration(seconds: 2)'), isTrue);
  });
}
