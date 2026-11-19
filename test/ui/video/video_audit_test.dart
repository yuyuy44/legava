import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 视频播放模块六维度审查护栏
void main() {
  String read(String path) => File(path).readAsStringSync();
  const page = 'lib/ui/video/video_player_activity.dart';

  test('进度保存含 durChapterTime（书架最近阅读排序）', () {
    final src = read(page);
    final start = src.indexOf('Future<void> _saveProgress()');
    final body = src.substring(start, start + 800);
    expect(body.contains('durChapterTime ='), isTrue);
  });

  test('切集前先保存上一集进度', () {
    final src = read(page);
    final start = src.indexOf('Future<void> _playChapter(');
    final body = src.substring(start, start + 1000);
    expect(body.contains('await _saveProgress()'), isTrue);
  });

  test('外开/复制用解析后的真实播放地址而非章节 URL', () {
    final src = read(page);
    expect(src.contains('String? _resolvedPlayUrl;'), isTrue);
    // 外开与复制都优先用解析地址
    expect(
      '_resolvedPlayUrl ?? _chapter?.url'.allMatches(src).length,
      greaterThanOrEqualTo(2),
    );
  });

  test('播放地址解析带请求头且补全相对地址', () {
    final src = read(page);
    final start = src.indexOf('Future<_PlayInfo?> _resolvePlayInfo(');
    final body = src.substring(start, start + 1000);
    expect(body.contains('NetworkUtils.getAbsoluteURL('), isTrue);
    expect(body.contains('source.getHeaderMap('), isTrue);
    expect(body.contains('VideoPlayerHelper.createController('), isFalse);
    // 播放器拿到 headers
    final play = src.indexOf('VideoPlayerHelper.createController(');
    expect(
      src.substring(play, play + 120).contains('headers: info.headers'),
      isTrue,
    );
  });

  test('已在书架退出路径也发 END_READ', () {
    final src = read(page);
    final start = src.indexOf('Future<void> _handleExit()');
    final body = src.substring(start, start + 700);
    expect(body.contains('SourceCallBack.endRead'), isTrue);
  });

  test('登录入口仅 hasLogin 时显示', () {
    final src = read(page);
    expect(src.contains('menuSource?.hasLogin() == true'), isTrue);
  });

  test('videoSetting preference 常量已落', () {
    final src = read('lib/constants/prefer_key.dart');
    expect(src.contains("videoSetting = 'videoSetting'"), isTrue);
  });

  test('5 个视频文案在 8 语言齐备且关键项已接线', () {
    const keys = [
      'video_play',
      'video_setting_summary',
      'float_permission_rationale',
      'no_more_chapter',
      'screen_landscape_reversed',
    ];
    for (final locale in ['zh', 'zh_TW', 'zh_HK', 'en', 'es', 'ja', 'pt', 'vi']) {
      final data = jsonDecode(
        File('assets/i18n/$locale.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      for (final key in keys) {
        expect(data[key], isA<String>(), reason: '$locale/$key');
      }
    }
    expect(read(page).contains("AppI18n.t('no_more_chapter')"), isTrue);
    expect(
      read('lib/ui/config/other_config_fragment.dart').contains(
        "'video_setting_summary'.getString",
      ),
      isTrue,
    );
  });
}
