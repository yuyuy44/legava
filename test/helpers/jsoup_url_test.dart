import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/jsoup_url.dart';

/// Jsoup 的 `absUrl` 语义
///
/// `package:html` 的元素没有 baseUri，Jsoup 的 `attr("abs:href")` 拿不到
/// 绝对地址就会拼出错误的章节链接。
void main() {
  const base = 'https://www.example.com/book/list?page=2';

  group('jsoupAbsUrl', () {
    test('根相对路径', () {
      expect(jsoupAbsUrl('/b/1', base), 'https://www.example.com/b/1');
    });

    test('文档相对路径', () {
      expect(
        jsoupAbsUrl('b/1', 'https://www.example.com/book/'),
        'https://www.example.com/book/b/1',
      );
    });

    test('协议相对地址继承 base 的 scheme', () {
      expect(
        jsoupAbsUrl('//cdn.example.com/a.png', base),
        'https://cdn.example.com/a.png',
      );
    });

    test('查询串与锚点', () {
      expect(
        jsoupAbsUrl('?page=3', 'https://www.example.com/list?page=2'),
        'https://www.example.com/list?page=3',
      );
      expect(
        jsoupAbsUrl('#c1', 'https://www.example.com/a'),
        'https://www.example.com/a#c1',
      );
    });

    test('已是绝对地址原样返回', () {
      expect(
        jsoupAbsUrl('https://other.com/x', base),
        'https://other.com/x',
      );
      // 非 http 协议也不动（书源里有 javascript:void(0) 这类）
      expect(jsoupAbsUrl('javascript:void(0)', base), 'javascript:void(0)');
    });

    test('空属性返回空串', () {
      expect(jsoupAbsUrl('', base), '');
      expect(jsoupAbsUrl('   ', base), '');
    });

    test('没有 base 时相对地址返回空串（Jsoup 语义）', () {
      expect(jsoupAbsUrl('/b/1', ''), '');
      // 但绝对地址仍然照常返回
      expect(jsoupAbsUrl('https://a.com/x', ''), 'https://a.com/x');
    });
  });

  group('jsoupEffectiveBase', () {
    test('没有 <base href> 时用传入的 base', () {
      expect(jsoupEffectiveBase(base, null), base);
      expect(jsoupEffectiveBase(base, ''), base);
    });

    test('<base href> 覆盖传入的 base', () {
      expect(
        jsoupEffectiveBase('https://www.example.com/book/a.html', '/root/'),
        'https://www.example.com/root/',
      );
    });

    test('<base href> 是相对地址且没有 base 时退回原值', () {
      expect(jsoupEffectiveBase('', '/root/'), '/root/');
    });
  });
}
