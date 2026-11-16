import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 两个播放器手势对齐（上游 VideoPlayer.kt 的五项交互）
void main() {
  const gestures = {
    '双击播放/暂停': 'onDoubleTap',
    '长按倍速开始': 'onLongPressStart',
    '长按倍速结束': 'onLongPressEnd',
    '纵向手势起点（亮度/音量分区）': 'onVerticalDragStart',
    '纵向手势更新': 'onVerticalDragUpdate',
    '横向快进/快退': 'onHorizontalDragUpdate',
  };

  for (final entry in gestures.entries) {
    test('主页面与直链页都实现了：${entry.key}', () {
      for (final path in [
        'lib/ui/video/video_player_activity.dart',
        'lib/ui/video/video_url_player_activity.dart',
      ]) {
        expect(
          File(path).readAsStringSync().contains('${entry.value}:'),
          isTrue,
          reason: '$path 缺少 ${entry.key}',
        );
      }
    });
  }

  test('直链页长按倍速真的调用 setPlaybackSpeed（此前只有配置项）', () {
    final source =
        File('lib/ui/video/video_url_player_activity.dart').readAsStringSync();
    expect(source.contains('_config.longPressSpeedValue'), isTrue);
    expect(source.contains('_speedBeforeLongPress'), isTrue);
    expect(
      source.indexOf('setPlaybackSpeed(_config.longPressSpeedValue)')! <
          source.indexOf('setPlaybackSpeed(_speedBeforeLongPress)'),
      isTrue,
    );
  });

  test('直链页左右滑用主页面同一套映射（200ms/px）', () {
    final source =
        File('lib/ui/video/video_url_player_activity.dart').readAsStringSync();
    expect(source.contains("import 'video_interaction.dart'"), isTrue);
    expect(source.contains('details.delta.dx * 200'), isTrue);
  });

  test('直链页亮度左半屏 / 音量右半屏', () {
    final source =
        File('lib/ui/video/video_url_player_activity.dart').readAsStringSync();
    expect(source.contains('MediaQuery.sizeOf(context).width / 2'), isTrue);
    expect(source.contains('setApplicationScreenBrightness'), isTrue);
    expect(source.contains('controller.setVolume(volume)'), isTrue);
  });
}
