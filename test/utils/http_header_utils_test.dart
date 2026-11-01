// Referer / 头值清理回归测试
//
// 背景：书源 URL 带 `##变体名`（如 `https://fanqienovel.com##漫画版`）时，
// 它被当成 Referer 传给 Rust HTTP 层会被整条拒绝：
//   Bad Header: invalid header 'Referer: https://fanqienovel.com##漫画版'
// 请求失败 → 封面永远加载不出来。
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/utils/http_header_utils.dart';

void main() {
  test('refererOf 去掉 ## 变体后缀', () {
    expect(refererOf('https://fanqienovel.com##漫画版'), 'https://fanqienovel.com');
  });

  test('refererOf 去掉章节锚点', () {
    expect(
      refererOf('https://example.com/page/123#456'),
      'https://example.com/page/123',
    );
  });

  test('refererOf 对普通 URL 原样返回', () {
    expect(refererOf('https://example.com/a?b=1'), 'https://example.com/a?b=1');
  });

  test('refererOf 处理 null / 空串', () {
    expect(refererOf(null), '');
    expect(refererOf(''), '');
  });

  test('含非 ASCII 时按百分号编码', () {
    final out = refererOf('https://example.com/漫画');
    expect(out.contains('漫画'), isFalse);
    expect(out.startsWith('https://example.com/'), isTrue);
  });

  test('去掉换行与制表符', () {
    expect(sanitizeHeaderValue('a\r\nb\tc'), 'abc');
  });

  test('可见 ASCII 保持不变', () {
    expect(
      sanitizeHeaderValue('Mozilla/5.0 (Windows NT 10.0; Win64; x64)'),
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64)',
    );
  });
}
