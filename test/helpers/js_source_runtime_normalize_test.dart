import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/js_source_runtime.dart';

void main() {
  test('normalizeInlineJsLib 展开本地代码与已缓存 URL', () {
    expect(normalizeInlineJsLib(null), '');
    expect(normalizeInlineJsLib('  '), '');
    expect(normalizeInlineJsLib('var a=1;'), 'var a=1;');

    final normalized = normalizeInlineJsLib(
      '{"a":"code1","b":"https://x/lib.js","c":"","d":"code2"}',
      resolveUrl: (url) => url == 'https://x/lib.js' ? 'cachedCode' : null,
    );
    expect(normalized, 'code1\ncachedCode\ncode2');
  });

  test('非法 JSON 与未命中 URL 按原样处理', () {
    const broken = '{not json';
    expect(normalizeInlineJsLib(broken), broken);
    expect(normalizeInlineJsLib('{"a":"https://x/miss.js"}'), '');
  });
}
