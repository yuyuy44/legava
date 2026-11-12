import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// HTTP TTS 原子发布 - 对应上游 HttpTtsFileCache / HttpTtsDownload
void main() {
  final source = File(
    'lib/services/http_read_aloud_service.dart',
  ).readAsStringSync();

  test('下载结果先写 .part 再 rename 发布', () {
    expect(source.contains(".part"), isTrue);
    expect(source.contains('partFile.writeAsBytes(bytes, flush: true)'), isTrue);
    expect(source.contains('partFile.rename(file.path)'), isTrue);
  });

  test('空响应不落盘（否则会缓存 0 字节且永远命中）', () {
    expect(source.contains('if (bytes.isEmpty)'), isTrue);
    expect(source.contains("throw StateError('empty http tts response')"),
        isTrue);
  });

  test('静音音频同样原子发布', () {
    expect(source.contains('partFile.rename(audioFile.path)'), isTrue);
  });

  test('启动时清理 .part 残留', () {
    final init = source.substring(
      source.indexOf('Future<void> _initCacheDir()'),
    );
    final body = init.substring(0, init.indexOf('\n  }') + 1);
    expect(body.contains("endsWith('.part')"), isTrue);
  });

  test('Windows 上先删目标再 rename', () {
    expect(source.contains('await file.delete();'), isTrue);
  });
}
