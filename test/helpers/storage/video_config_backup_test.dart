import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/config/video_play_config.dart';

/// videoConfig.xml 跨端兼容护栏
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('上游 5 个视频 key 与本端常量逐字一致', () {
    expect(VideoPlayConfig.keyAutoPlay, 'autoPlay');
    expect(VideoPlayConfig.keyStartFull, 'startFull');
    expect(VideoPlayConfig.keyDefaultFloatWindow, 'defaultFloatWindow');
    expect(VideoPlayConfig.keyFullBottomProgressBar, 'fullBottomProgressBar');
    expect(VideoPlayConfig.keyLongPressSpeed, 'longPressSpeed');
  });

  test('videoConfig.xml 在备份白名单并由专用函数导出', () {
    final backup = read('lib/helpers/storage/backup.dart');
    expect(backup.contains("'videoConfig.xml'"), isTrue);
    expect(backup.contains('_backupVideoConfig(bp)'), isTrue);
    final start = backup.indexOf('static Future<void> _backupVideoConfig(');
    final body = backup.substring(start, start + 2200);
    expect(body.contains('videoConfig.xml'), isTrue);
    // 只导出 5 个上游 key，不含本端扩展
    for (final key in [
      'keyAutoPlay',
      'keyStartFull',
      'keyDefaultFloatWindow',
      'keyFullBottomProgressBar',
      'keyLongPressSpeed',
    ]) {
      expect(body.contains('VideoPlayConfig.$key'), isTrue, reason: key);
    }
    expect(body.contains('keyGesturesEnabled'), isFalse);
    expect(body.contains('keySeekStepMs'), isFalse);
  });

  test('恢复只接受 5 个已知 key，防未知键污染', () {
    final restore = read('lib/helpers/storage/restore.dart');
    expect(restore.contains('_restoreVideoConfig(path)'), isTrue);
    final start = restore.indexOf('static Future<void> _restoreVideoConfig(');
    final body = restore.substring(start, start + 1400);
    expect(body.contains('final allowed = {'), isTrue);
    expect(body.contains('allowed.contains(key)'), isTrue);
    expect(body.contains("type == 'boolean'"), isTrue);
    expect(body.contains("type == 'int'"), isTrue);
  });
}
