import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 视频设置：上游 5 项 + 本端扩展的手势可自定义项
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('配置层提供手势总开关与快进步长（含边界）', () {
    final config = read('lib/helpers/config/video_play_config.dart');
    expect(config.contains('keyGesturesEnabled'), isTrue);
    expect(config.contains('get gesturesEnabled'), isTrue);
    expect(config.contains('?? true'), isTrue, reason: '手势默认开');
    expect(config.contains('keySeekStepMs'), isTrue);
    expect(config.contains('minSeekStepMs = 100'), isTrue);
    expect(config.contains('maxSeekStepMs = 5000'), isTrue);
    expect(config.contains('defaultSeekStepMs = 500'), isTrue);
  });

  test('两个播放器的手势都受总开关守门', () {
    for (final path in [
      'lib/ui/video/video_player_activity.dart',
      'lib/ui/video/video_url_player_activity.dart',
    ]) {
      final source = read(path);
      expect(
        source.contains('_config.gesturesEnabled'),
        isTrue,
        reason: '$path 未接手势开关',
      );
    }
  });

  test('设置弹窗暴露两个新开关，且 8 语言齐备', () {
    final dialog = read('lib/ui/video/video_settings_dialog.dart');
    for (final key in [
      'video_gestures',
      'video_gestures_summary',
      'video_seek_step',
      'video_seek_step_summary',
    ]) {
      final camel =
          key.split('_').first +
          key
              .split('_')
              .skip(1)
              .map(
                (part) => part.isEmpty
                    ? ''
                    : part[0].toUpperCase() + part.substring(1),
              )
              .join();
      expect(
        dialog.contains("'$key'") || dialog.contains('I18nFmt.$camel('),
        isTrue,
        reason: '设置弹窗缺 $key（t / I18nFmt 均可）',
      );
      for (final lang in [
        'zh',
        'en',
        'zh_TW',
        'zh_HK',
        'ja',
        'pt',
        'es',
        'vi',
      ]) {
        expect(
          read('assets/i18n/$lang.json').contains('"$key"'),
          isTrue,
          reason: '$lang 缺 $key',
        );
      }
    }
  });
}
