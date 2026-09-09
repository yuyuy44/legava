import 'package:flutter_test/flutter_test.dart';
import 'package:legava_flutter/utils/regex_extensions.dart';
import 'package:legava_flutter/models/analyze_rule/analyze_by_jsoup.dart';

void main() {
  group('CSS Attribute Extraction Tests', () {
    test('Extract href attribute', () {
      const html = '<a href="/page/1">链接</a>';
      final analyzer = AnalyzeByJSoup(html);

      // 需要传入 cssMode: true，因为 a@href 是 CSS 选择器+属性名格式
      final result = analyzer.getString('a@href', cssMode: true);
      expect(result, equals('/page/1'));
    });

    test('Extract src attribute', () {
      const html = '<img src="https://example.com/img.jpg" />';
      final analyzer = AnalyzeByJSoup(html);

      final result = analyzer.getString('img@src', cssMode: true);
      expect(result, equals('https://example.com/img.jpg'));
    });

    test('Extract alt attribute', () {
      const html = '<img src="test.jpg" alt="测试图片" />';
      final analyzer = AnalyzeByJSoup(html);

      final result = analyzer.getString('img@alt', cssMode: true);
      expect(result, equals('测试图片'));
    });

    test('Extract title attribute', () {
      const html = '<div title="标题文本">内容</div>';
      final analyzer = AnalyzeByJSoup(html);

      final result = analyzer.getString('div@title', cssMode: true);
      expect(result, equals('标题文本'));
    });

    test('Extract HTML content', () {
      const html = '<div><p>段落</p></div>';
      final analyzer = AnalyzeByJSoup(html);

      final result = analyzer.getString('div@html', cssMode: true);
      expect(result, contains('<p>段落</p>'));
    });

    test('Extract inner HTML', () {
      const html = '<div><p>段落</p></div>';
      final analyzer = AnalyzeByJSoup(html);

      // innerHtml 属性在 _getResultLast 中没有专门处理（只有 html），
      // 使用 getInnerHtml 方法代替
      final result = analyzer.getInnerHtml('div');
      expect(result, equals('<p>段落</p>'));
    });

    test('Default to text extraction', () {
      const html = '<div class="title">标题</div>';
      final analyzer = AnalyzeByJSoup(html);

      // 不指定属性，默认提取文本，需要 cssMode: true
      final result = analyzer.getString('.title', cssMode: true);
      expect(result, equals('标题'));
    });

    test('Explicit text extraction', () {
      const html = '<div class="title">标题</div>';
      final analyzer = AnalyzeByJSoup(html);

      final result = analyzer.getString('.title@text', cssMode: true);
      expect(result, equals('标题'));
    });

    test('Extract multiple hrefs', () {
      const html = '''
        <a href="/link1">链接1</a>
        <a href="/link2">链接2</a>
        <a href="/link3">链接3</a>
      ''';
      final analyzer = AnalyzeByJSoup(html);

      final result = analyzer.getString('a@href', cssMode: true);
      expect(result, equals('/link1\n/link2\n/link3'));
    });

    test('Custom attribute extraction', () {
      const html = '<div data-id="12345">内容</div>';
      final analyzer = AnalyzeByJSoup(html);

      final result = analyzer.getString('div@data-id', cssMode: true);
      expect(result, equals('12345'));
    });

    test('Attribute not found returns null', () {
      const html = '<div>内容</div>';
      final analyzer = AnalyzeByJSoup(html);

      final result = analyzer.getString('div@nonexistent', cssMode: true);
      expect(result, isNull);
    });

    test('Complex selector with attribute', () {
      const html = '''
        <div class="book-list">
          <a class="book-link" href="/book/1">书名1</a>
          <a class="book-link" href="/book/2">书名2</a>
        </div>
      ''';
      final analyzer = AnalyzeByJSoup(html);

      final result = analyzer.getString('.book-list .book-link@href', cssMode: true);
      expect(result, equals('/book/1\n/book/2'));
    });

    test('OwnText extraction (direct text only)', () {
      const html = '<div>直接文本<span>子元素文本</span></div>';
      final analyzer = AnalyzeByJSoup(html);

      final result = analyzer.getString('div@owntext', cssMode: true);
      expect(result, equals('直接文本'));
    });

    test('TextNodes extraction (all text nodes)', () {
      const html = '<div>文本1<span>文本2</span>文本3</div>';
      final analyzer = AnalyzeByJSoup(html);

      // textNodes 只提取直属文本节点，不包含子元素中的文本
      // "文本2" 在 <span> 元素内，不是 div 的直属文本节点
      final result = analyzer.getString('div@textnodes', cssMode: true);
      expect(result, contains('文本1'));
      expect(result, contains('文本3'));
      // "文本2" 在 <span> 子元素中，不会被 textNodes 提取
    });
  });

  group('Regex replaceWithTimeout JS Execution Tests', () {
    test('Basic JS replacement with result variable', () async {
      final result = await RegexExtensions.replaceWithTimeout(
        'Hello World',
        RegExp(r'World'),
        '@js:result.toUpperCase()',
      );

      expect(result, equals('Hello WORLD'));
    }, skip: '需要 QuickJS 运行时环境，CI 中不可用');

    test('JS replacement with string manipulation', () async {
      final result = await RegexExtensions.replaceWithTimeout(
        'abc123def',
        RegExp(r'\d+'),
        '@js:result.replace(/[0-9]/g, "*")',
      );

      expect(result, equals('abc***def'));
    }, skip: '需要 QuickJS 运行时环境，CI 中不可用');

    test('Multiple matches JS replacement', () async {
      final result = await RegexExtensions.replaceWithTimeout(
        'aaa bbb aaa',
        RegExp(r'aaa'),
        '@js:result.toUpperCase()',
      );

      expect(result, equals('AAA bbb AAA'));
    }, skip: '需要 QuickJS 运行时环境，CI 中不可用');

    test('No match returns original', () async {
      final result = await RegexExtensions.replaceWithTimeout(
        'Hello World',
        RegExp(r'XYZ'),
        '@js:result.toUpperCase()',
      );

      expect(result, equals('Hello World'));
    }, skip: '需要 QuickJS 运行时环境，CI 中不可用');

    test('JS error falls back to plain replacement', () async {
      // 无效的 JS 代码会降级为普通替换
      final result = await RegexExtensions.replaceWithTimeout(
        'Hello World',
        RegExp(r'World'),
        '@js:invalid syntax here',
      );

      // 降级后会简单替换为 "invalid syntax here"
      expect(result, equals('Hello invalid syntax here'));
    }, skip: '需要 QuickJS 运行时环境，CI 中不可用');

    test('Plain replacement without @js: prefix', () async {
      final result = await RegexExtensions.replaceWithTimeout(
        'Hello World',
        RegExp(r'World'),
        'Flutter',
      );

      expect(result, equals('Hello Flutter'));
    });
  });
}
