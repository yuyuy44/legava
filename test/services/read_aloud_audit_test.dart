import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 朗读/音频播放模块六维度审查护栏
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('ReadConfig.copyWith 覆盖全部 16 个字段（含上一批补的 4 个）', () {
    final src = read('lib/data/entities/book.dart');
    final start = src.indexOf('ReadConfig copyWith(');
    final body = src.substring(start, start + 2400);
    for (final field in [
      'reverseToc',
      'reverseTocDisplay',
      'tocExpanded',
      'playMode',
      'playSpeed',
      'pageAnim',
      'reSegment',
      'useReplaceRule',
      'ttsEngine',
      'closeCredits',
    ]) {
      expect(body.contains('$field,'), isTrue, reason: '参数 $field');
      expect(body.contains('$field: $field ?? this.$field'), isTrue, reason: '映射 $field');
    }
  });

  test('HttpTTS.pauseDuration 字段与编辑 UI 齐备', () {
    final entity = read('lib/data/entities/http_tts.dart');
    expect(entity.contains("JsonKey(name: 'pauseDuration'"), isTrue);
    expect(entity.contains('int pauseDuration;'), isTrue);
    expect(entity.contains('this.pauseDuration = 0'), isTrue);
    expect(entity.contains('pauseDuration: pauseDuration ?? this.pauseDuration'), isTrue);

    final dialog = read('lib/ui/book/read/config/http_tts_edit_dialog.dart');
    expect(dialog.contains('_pauseDurationController'), isTrue);
    expect(dialog.contains("'http_tts_pause_duration'.getString"), isTrue);
    expect(dialog.contains('10000'), isTrue, reason: '上游 clamp 0-10000');

    final service = read('lib/services/http_read_aloud_service.dart');
    expect(service.contains('_effectiveParagraphInterval()'), isTrue);
    expect(service.contains('_httpTTS?.pauseDuration'), isTrue);
  });

  test('HTTP TTS 二进制路径拦住文本错误页', () {
    final src = read('lib/services/http_read_aloud_service.dart');
    expect(src.contains('_looksLikeTextError(audioBytes)'), isTrue);
    final start = src.indexOf('static bool _looksLikeTextError(');
    final body = src.substring(start, start + 500);
    expect(body.contains('0x3C'), isTrue, reason: '<');
    expect(body.contains('0x7B'), isTrue, reason: '{');
  });

  test('audioCacheTreeUri preference 常量已落（防键名漂移）', () {
    final src = read('lib/constants/prefer_key.dart');
    expect(src.contains("audioCacheTreeUri = 'audioCacheTreeUri'"), isTrue);
  });

  test('5 个朗读文案在 8 语言齐备', () {
    const keys = [
      'http_tts_pause_duration',
      'audio_stop_chapters',
      'audio_chapter_progress',
      'review_play_audio',
      'review_pause_audio',
    ];
    for (final locale in ['zh', 'zh_TW', 'zh_HK', 'en', 'es', 'ja', 'pt', 'vi']) {
      final data = jsonDecode(
        File('assets/i18n/$locale.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      for (final key in keys) {
        expect(data[key], isA<String>(), reason: '$locale/$key');
      }
    }
  });

  test('复核排除项不被误改：朗读过程仍持续落盘进度', () {
    final src = read('lib/services/base_read_aloud_service.dart');
    expect(src.contains('notifier.saveProgress()'), isTrue);
    expect(src.contains('book.config.paragraphAnchor = anchor'), isTrue);
  });
}
