import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/image_loader.dart';

void main() {
  group('coverCacheKey 签名参数归一化', () {
    test('剥掉 x-expires / sign 后两次刷新命中同一 key', () {
      const a =
          'https://img.example.com/cover/123.jpg?x-expires=1700000000&sign=aaa';
      const b =
          'https://img.example.com/cover/123.jpg?x-expires=1700009999&sign=bbb';
      expect(coverCacheKey(a), coverCacheKey(b));
      expect(coverCacheKey(a), 'https://img.example.com/cover/123.jpg');
    });

    test('保留会改变图片内容的参数', () {
      const a =
          'https://img.example.com/c.jpg?w=200&x-expires=1&sign=a';
      const b =
          'https://img.example.com/c.jpg?w=800&x-expires=2&sign=b';
      expect(coverCacheKey(a), isNot(coverCacheKey(b)));
      expect(coverCacheKey(a), contains('w=200'));
    });

    test('保留含义不明的参数（t / token / timestamp）', () {
      const a = 'https://img.example.com/c.jpg?t=1&x-expires=1';
      const b = 'https://img.example.com/c.jpg?t=2&x-expires=2';
      expect(coverCacheKey(a), isNot(coverCacheKey(b)));
    });

    test('常见 CDN 签名参数都能剥掉', () {
      const cases = [
        'https://x.com/a.jpg?Expires=1&Signature=xx&Key-Pair-Id=K',
        'https://x.com/a.jpg?q-signature=xx&q-sign-time=1;2&q-key-time=1;2',
        'https://x.com/a.jpg?X-Amz-Signature=xx&X-Amz-Expires=600'
            '&X-Amz-Credential=abc&X-Amz-SignedHeaders=host',
        'https://x.com/a.jpg?x-cos-signature=xx&x-cos-security-token=yy',
        'https://x.com/a.jpg?OSSAccessKeyId=xx&Expires=1&Signature=yy',
      ];
      for (final url in cases) {
        expect(coverCacheKey(url), 'https://x.com/a.jpg', reason: url);
      }
    });

    test('没有易变参数时原样返回（兼容老缓存）', () {
      const url = 'https://x.com/a.jpg?w=200&h=300';
      expect(coverCacheKey(url), url);
    });

    test('去掉 fragment', () {
      expect(
        coverCacheKey('https://x.com/a.jpg#itemId=42'),
        'https://x.com/a.jpg',
      );
    });

    test('非法 URL 原样返回', () {
      expect(coverCacheKey('not a url'), 'not a url');
    });
  });
}
