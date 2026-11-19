import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 音频缓存阶段 D 护栏
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('流式下载：AnalyzeUrl.downloadToFile 用 ResponseType.stream', () {
    final src = read('lib/models/analyze_rule/analyze_url.dart');
    final start = src.indexOf('Future<int> downloadToFile(');
    final body = src.substring(start, start + 3200);
    expect(body.contains('ResponseType.stream'), isTrue);
    expect(body.contains('content-length'), isTrue);
    expect(body.contains('HttpStackConfig.rulesUseRust'), isTrue, reason: 'Rust栈回退');
    expect(body.contains('received != total'), isTrue, reason: '完整性校验');
  });

  test('缓存管理器用流式下载替掉整包字节', () {
    final src = read('lib/helpers/audio/audio_cache_manager.dart');
    expect(src.contains('analyzeUrl.downloadToFile('), isTrue);
    expect(src.contains('getByteArrayAwait()'), isFalse);
    expect(src.contains('Uint8List'), isFalse);
  });

  test('批量队列：串行/去重/取消令牌/进度回调', () {
    final src = read('lib/services/audio_cache_service.dart');
    expect(src.contains('if (_running)'), isTrue);
    expect(src.contains('void cancel() => _cancelled = true'), isTrue);
    expect(src.contains('AudioCacheManager.listCachedChapterKeys('), isTrue);
    expect(src.contains('cachedKeys.contains(key)'), isTrue);
    expect(src.contains('onProgress?.call('), isTrue);
    expect(src.contains('chapter.isVolume'), isTrue, reason: '跳过分卷');
  });

  test('播放页有批量缓存入口与取消逻辑', () {
    final src = read('lib/ui/book/audio/audio_play_activity.dart');
    expect(src.contains("value: 'cache_next_10'"), isTrue);
    expect(src.contains('AudioCacheService.instance.cancel()'), isTrue);
    expect(src.contains('AudioCacheService.instance.start('), isTrue);
  });

  test('目录页把音频缓存 key 纳入缓存标记', () {
    final vm = read('lib/ui/book/toc/toc_view_model.dart');
    expect(vm.contains('AudioCacheManager.listCachedChapterKeys('), isTrue);
    final frag = read('lib/ui/book/toc/chapter_list_fragment.dart');
    expect(frag.contains('AudioCacheKey.from(chapter).value'), isTrue);
  });

  test('本地缓存播放失败删缓存回源一次', () {
    final src = read('lib/view_models/audio_play.dart');
    expect(src.contains('_cachedRetryAttempted'), isTrue);
    expect(src.contains('AudioCacheManager.removeCachedChapter('), isTrue);
    final start = src.indexOf('Future<void> _doPlay(');
    expect(
      src.substring(start, start + 1800).contains('!playUrl.startsWith(\'http://\')'),
      isTrue,
    );
  });

  test('阶段 D 补的 2 个文案在 8 语言齐备（含修上批遗漏）', () {
    for (final key in ['audio_cache_start_range', 'audio_cache_range']) {
      for (final locale in [
        'zh', 'zh_TW', 'zh_HK', 'en', 'es', 'ja', 'pt', 'vi',
      ]) {
        final data = jsonDecode(
          File('assets/i18n/$locale.json').readAsStringSync(),
        ) as Map<String, dynamic>;
        expect(data[key], isA<String>(), reason: '$locale/$key');
      }
    }
  });
}
