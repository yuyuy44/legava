import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/source_share_passphrase.dart';

/// 分享口令编解码测试（对应上游 SourceSharePassphrase 行为）
void main() {
  const fixedTime = 1750000000000; // 2025-06-15 附近

  group('SourceSharePassphrase.encode/decode 往返', () {
    test('https URL 往返还原', () {
      const url = 'https://example.com/autoTask.json';
      final passphrase = SourceSharePassphrase.encode(
        url,
        SharePassphraseType.autoTask,
        7,
        time: fixedTime,
      );
      final result = SourceSharePassphrase.decode(
        passphrase,
        time: fixedTime,
      );
      expect(result, isA<PassphraseSuccess>());
      final success = result as PassphraseSuccess;
      expect(success.url, url);
      expect(success.type, SharePassphraseType.autoTask);
      expect(success.customWord, 'Legado');
      // 有效期 7 天（口令令牌取毫秒前 7 位，解码侧按上游精度还原）
      final expected =
          int.parse((fixedTime + 7 * 24 * 60 * 60 * 1000).toString().substring(0, 7)) *
          1000000;
      expect(success.expiresAt, expected);
    });

    test('http URL 往返还原', () {
      const url = 'http://legado.cn/rw.json';
      final passphrase = SourceSharePassphrase.encode(
        url,
        SharePassphraseType.autoTask,
        0,
        time: fixedTime,
      );
      final result = SourceSharePassphrase.decode(
        passphrase,
        time: fixedTime + 100000,
      );
      expect(result, isA<PassphraseSuccess>());
      expect((result as PassphraseSuccess).url, url);
      // expiryDays=0 → 永久
      expect(result.expiresAt, 0);
    });

    test('永久口令不会过期', () {
      const url = 'https://a.com/x.json';
      final passphrase = SourceSharePassphrase.encode(
        url,
        SharePassphraseType.autoTask,
        0,
        time: fixedTime,
      );
      final result = SourceSharePassphrase.decode(
        passphrase,
        time: fixedTime + 365 * 24 * 60 * 60 * 1000,
      );
      expect(result, isA<PassphraseSuccess>());
    });

    test('过期口令返回 Expired', () {
      const url = 'https://a.com/x.json';
      final passphrase = SourceSharePassphrase.encode(
        url,
        SharePassphraseType.autoTask,
        1,
        time: fixedTime,
      );
      final result = SourceSharePassphrase.decode(
        passphrase,
        time: fixedTime + 2 * 24 * 60 * 60 * 1000,
      );
      expect(result, isA<PassphraseExpired>());
    });

    test('其他类型码往返', () {
      for (final type in SharePassphraseType.values) {
        final passphrase = SourceSharePassphrase.encode(
          'https://a.com/t.json',
          type,
          7,
          time: fixedTime,
        );
        final result = SourceSharePassphrase.decode(
          passphrase,
          time: fixedTime,
        );
        expect(result, isA<PassphraseSuccess>());
        expect((result as PassphraseSuccess).type, type);
      }
    });
  });

  group('SourceSharePassphrase 异常输入', () {
    test('无口令前缀返回 NotFound', () {
      expect(
        SourceSharePassphrase.decode('普通文本'),
        isA<PassphraseNotFound>(),
      );
    });

    test('结构不完整返回 Invalid', () {
      expect(
        SourceSharePassphrase.decode('复制口令到阅读导入残缺'),
        isA<PassphraseInvalid>(),
      );
    });

    test('非法类型码返回 Invalid', () {
      final passphrase = SourceSharePassphrase.encode(
        'https://a.com/x.json',
        SharePassphraseType.autoTask,
        7,
        time: fixedTime,
      );
      // 篡改类型码 rw → zz
      final tampered = passphrase.replaceFirst('！rw©', '！zz©');
      expect(
        SourceSharePassphrase.decode(tampered, time: fixedTime),
        isA<PassphraseInvalid>(),
      );
    });

    test('有效期含非数字返回 Invalid', () {
      final passphrase = SourceSharePassphrase.encode(
        'https://a.com/x.json',
        SharePassphraseType.autoTask,
        7,
        time: fixedTime,
      );
      final tampered = passphrase.replaceFirst(
        RegExp(r'©\d+¥'),
        '©abc¥',
      );
      expect(
        SourceSharePassphrase.decode(tampered, time: fixedTime),
        isA<PassphraseInvalid>(),
      );
    });

    test('非 http(s) URL 不可编码', () {
      expect(SourceSharePassphrase.canEncode('ftp://a.com/x'), false);
      expect(SourceSharePassphrase.canEncode('not a url'), false);
    });

    test('含不安全 token 的 URL 不可编码', () {
      expect(
        SourceSharePassphrase.canEncode('https://a.com/x！y'),
        false,
      );
    });

    test('正常 URL 可编码', () {
      expect(
        SourceSharePassphrase.canEncode('https://a.com/x.json'),
        true,
      );
    });
  });

  group('SharePassphraseType.fromCode', () {
    test('rw → autoTask', () {
      expect(
        SharePassphraseType.fromCode('rw'),
        SharePassphraseType.autoTask,
      );
    });

    test('未知码返回 null', () {
      expect(SharePassphraseType.fromCode('zz'), isNull);
    });
  });
}
