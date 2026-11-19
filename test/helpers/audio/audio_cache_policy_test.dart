import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/helpers/audio/audio_cache_key.dart';
import 'package:legava/helpers/audio/audio_cache_policy.dart';
import 'package:legava/utils/md5_utils.dart';

/// 音频缓存策略（对应上游 AudioCachePolicyTest 的 7 个用例）
void main() {
  group('AudioCacheKey 稳定性', () {
    test('优先用 URL，URL 为空才用标题', () {
      final withUrl = AudioCacheKey.fromStrings('http://a/1.mp3', '标题A');
      final onlyTitle = AudioCacheKey.fromStrings('', '标题A');
      expect(withUrl.value, MD5Utils.md5Encode16('http://a/1.mp3'));
      expect(onlyTitle.value, MD5Utils.md5Encode16('标题A'));
    });

    test('改 index/标题 key 不变', () {
      final a = AudioCacheKey.from(
        BookChapter(index: 1, title: '第1章', url: 'u1'),
      );
      final b = AudioCacheKey.from(
        BookChapter(index: 99, title: '改过的标题', url: 'u1'),
      );
      expect(a, b);
    });

    test('非法 key 解析返回 null', () {
      expect(AudioCacheKey.parse('short'), isNull);
      expect(AudioCacheKey.parse('g' * 16), isNull);
      expect(AudioCacheKey.parse('ABCDEF0123456789'), isNotNull);
    });
  });

  group('范围归一化', () {
    test('钳制到章节数内', () {
      expect(AudioCachePolicy.normalizeRange(2, 10, 5), [2, 3, 4]);
    });

    test('非法范围返回 null', () {
      expect(AudioCachePolicy.normalizeRange(-1, 3, 5), isNull);
      expect(AudioCachePolicy.normalizeRange(3, 2, 5), isNull);
      expect(AudioCachePolicy.normalizeRange(5, 6, 5), isNull);
    });
  });

  group('可缓存性与扩展名', () {
    test('HLS/JSON/空串拒绝', () {
      for (final url in ['', '[]', '{}', 'http://a/x.m3u8', 'http://a/x.m3u']) {
        expect(AudioCachePolicy.isCacheablePlayUrl(url), isFalse, reason: url);
      }
      expect(AudioCachePolicy.isCacheablePlayUrl('http://a/x.mp3'), isTrue);
    });

    test('Content-Type 优先，HLS 的 mpegurl 直接拒绝', () {
      expect(
        AudioCachePolicy.detectExtension(
          contentType: 'audio/mpeg',
          playUrl: 'http://a/x',
        ),
        'mp3',
      );
      expect(
        AudioCachePolicy.detectExtension(
          contentType: 'application/vnd.apple.mpegurl',
          playUrl: 'http://a/x.m3u8',
        ),
        isNull,
      );
    });

    test('URL 后缀兜底，非白名单扩展返回 null', () {
      expect(
        AudioCachePolicy.detectExtension(playUrl: 'http://a/x.mp3?t=1'),
        'mp3',
      );
      expect(
        AudioCachePolicy.detectExtension(playUrl: 'http://a/x.m3u8'),
        isNull,
      );
    });
  });

  group('文件名与元数据', () {
    const keyHex = 'abcdef0123456789';
    final key = AudioCacheKey.parse(keyHex)!;

    test('文件名格式与往返解析', () {
      final name = AudioCachePolicy.fileName(
        chapterIndex: 7,
        key: key,
        chapterTitle: '第7章:测试',
        playUrl: 'http://a/7.mp3',
        revision: 'deadbeef',
        extension: 'mp3',
      );
      expect(name, startsWith('00007_${keyHex}_'));
      expect(name, endsWith('_deadbeef.mp3'));
      final parsed = AudioCachePolicy.parseFileName(name);
      expect(parsed, isNotNull);
      expect(parsed!.chapterIndex, 7);
      expect(parsed.key, key);
      expect(parsed.extension, 'mp3');
    });

    test('标题安全化：控制字符/非法字符/超长', () {
      final title = '${String.fromCharCode(0x01)}a/b:c\\d*e?"<f>|${
        'x' * 60
      }';
      final safe = AudioCachePolicy.safeTitle(title);
      expect(safe.length, 40);
      expect(safe.contains('/'), isFalse);
      expect(safe.contains(':'), isFalse);
      expect(AudioCachePolicy.safeTitle(''), 'chapter');
    });

    test('完整性：size>0 且期望值一致', () {
      expect(AudioCachePolicy.isCompleteFile(100, 100), isTrue);
      expect(AudioCachePolicy.isCompleteFile(100, null), isTrue);
      expect(AudioCachePolicy.isCompleteFile(0, 0), isFalse);
      expect(AudioCachePolicy.isCompleteFile(100, 99), isFalse);
    });

    test('元数据编码/校验与篡改检测', () {
      const url = 'http://a/x.mp3';
      final encoded = AudioCachePolicy.encodeMetadata(url);
      expect(AudioCachePolicy.decodeMetadata(encoded, expectedPlayUrl: url), url);
      // 篡改 MD5 行 → 校验失败
      final tampered = encoded.replaceFirst(
        MD5Utils.md5Encode16(url),
        '0000000000000000',
      );
      expect(
        AudioCachePolicy.decodeMetadata(tampered, expectedPlayUrl: url),
        isNull,
      );
    });
  });
}
