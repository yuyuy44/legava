import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 视频后台播放/通知/媒体按钮护栏
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('MediaButtonReceiver 有视频模式分派（不误触发朗读）', () {
    final src = read('lib/receivers/media_button_receiver.dart');
    expect(src.contains('static bool Function()? isVideoPlaying;'), isTrue);
    expect(src.contains('onVideoPlayPause'), isTrue);
    expect(src.contains('onVideoPrevious'), isTrue);
    expect(src.contains('onVideoNext'), isTrue);
    expect(src.contains('onVideoStop'), isTrue);
    final start = src.indexOf('Future<bool> handleMediaButton(');
    final body = src.substring(start, start + 700);
    expect(body.contains('final inVideo = isVideoPlaying?.call()'), isTrue);
    expect(body.contains('if (inVideo)'), isTrue);
    expect(body.contains('onVideoPlayPause?.call()'), isTrue);
  });

  test('AudioHandler 视频分支 + 单例 + 视频通知', () {
    final src = read('lib/services/audio_service_handler.dart');
    expect(src.contains('static LegavaAudioHandler? get instance'), isTrue);
    expect(src.contains('_instance = handler'), isTrue);
    expect(src.contains('void updateVideoNotification('), isTrue);
    final play = src.indexOf('Future<void> play()');
    expect(
      src.substring(play, play + 500).contains('onVideoPlayPause?.call()'),
      isTrue,
    );
    final stop = src.indexOf('Future<void> stop()');
    expect(
      src.substring(stop, stop + 500).contains('onVideoStop?.call()'),
      isTrue,
    );
  });

  test('视频页注册/注销媒体按钮 + 更新通知', () {
    final src = read('lib/ui/video/video_player_activity.dart');
    expect(src.contains('_registerMediaButtons()'), isTrue);
    expect(src.contains('_unregisterMediaButtons()'), isTrue);
    expect(src.contains('_updateVideoNotification()'), isTrue);
    final init = src.indexOf('void initState()');
    expect(
      src.substring(init, init + 300).contains('_registerMediaButtons()'),
      isTrue,
    );
    final dispose = src.indexOf('void dispose()');
    expect(
      src.substring(dispose, dispose + 300).contains('_unregisterMediaButtons()'),
      isTrue,
    );
  });

  test('视频页申请/放弃音频焦点', () {
    final src = read('lib/ui/video/video_player_activity.dart');
    expect(src.contains("import '../../helpers/media_help.dart';"), isTrue);
    expect(src.contains('MediaHelp().requestAudioFocus()'), isTrue);
    expect(src.contains('MediaHelp().abandonAudioFocus()'), isTrue);
  });
}
