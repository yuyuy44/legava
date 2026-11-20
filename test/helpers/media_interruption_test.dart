import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 音频焦点中断（来电/其它 App 抢占）护栏
void main() {
  test('MediaHelp 暴露 interruptionEventStream', () {
    final src = File('lib/helpers/media_help.dart').readAsStringSync();
    final start = src.indexOf('Future<Stream<AudioInterruptionEvent>> interruptionEvents()');
    expect(start, greaterThan(0));
    final body = src.substring(start, start + 400);
    expect(body.contains('interruptionEventStream'), isTrue);
    expect(body.contains('await init()'), isTrue);
  });

  test('视频页订阅中断：begin 暂停、end 恢复、duck 忽略', () {
    final src = File(
      'lib/ui/video/video_player_activity.dart',
    ).readAsStringSync();
    final start = src.indexOf('Future<void> _subscribeAudioInterruptions()');
    final body = src.substring(start, start + 1300);
    expect(body.contains('MediaHelp().interruptionEvents()'), isTrue);
    expect(body.contains('event.begin'), isTrue);
    expect(
      body.contains('AudioInterruptionType.duck'),
      isTrue,
      reason: 'duck 不暂停',
    );
    expect(body.contains('controller.pause()'), isTrue);
    expect(body.contains('controller.play()'), isTrue);
    expect(body.contains('_wasPlayingBeforeInterruption'), isTrue);
  });

  test('生命周期：init 订阅、dispose 取消', () {
    final src = File(
      'lib/ui/video/video_player_activity.dart',
    ).readAsStringSync();
    expect(src.contains('_subscribeAudioInterruptions()'), isTrue);
    final dispose = src.indexOf('void dispose()');
    expect(
      src.substring(dispose, dispose + 500).contains('_interruptionSub?.cancel()'),
      isTrue,
    );
  });
}
