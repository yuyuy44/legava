import 'package:flutter_test/flutter_test.dart';
import 'package:legava_flutter/ui/widget/code/lang_legado.dart';
import 'package:re_highlight/re_highlight.dart';

void main() {
  late Highlight highlight;

  setUp(() {
    highlight = Highlight()..registerLanguage('legado', langLegado);
  });

  /// 用 HighlightResult.toHtml() 验证着色结果。
  ///
  /// code_forge 的编辑器需要 Rust 后端（RustLib.init），单测无法渲染；
  /// 但 re_highlight 的语言解析本身是纯 Dart，可直接校验。
  String htmlOf(String code) =>
      highlight.highlight(code: code, language: 'legado').toHtml();

  group('langLegado Legado 专有规则', () {
    test('@js: 被标记为 Legado 规则', () {
      final html = htmlOf('@js:result');

      expect(html, contains('hljs-regexp'));
    });

    test('全部 Legado 标记均被识别', () {
      for (final tag in <String>['@js:', '@Json:', '@css:', '@XPath:', '@@', '||', '&&', '%%']) {
        expect(
          htmlOf('result $tag rest'),
          contains('hljs-regexp'),
          reason: '$tag 应被识别为 Legado 规则',
        );
      }
    });

    test('JSON 结构符号被标记为 attr', () {
      final html = htmlOf('{"a":1}');

      expect(html, contains('hljs-attr'));
    });

    test('换行转义被标记为 comment', () {
      // raw 字符串即字面量 \n（反斜杠 + n），对应书源里的换行转义
      final html = htmlOf(r'a\nb');

      expect(html, contains('hljs-comment'));
    });

    test('运算符被标记为 keyword', () {
      final html = htmlOf('a == b');

      expect(html, contains('hljs-keyword'));
    });
  });

  group('langLegado 通用语法兜底', () {
    test('JS 关键字仍被高亮（由 Dart 语言定义覆盖）', () {
      final html = htmlOf('var hello = "world";');

      expect(html, contains('hljs-keyword'));
    });

    test('字符串仍被高亮', () {
      final html = htmlOf('var hello = "world";');

      expect(html, contains('hljs-string'));
    });
  });

  group('langLegado 真实书源片段', () {
    test('典型书源 JSON 不抛异常且有着色', () {
      const src = '{"bookSourceName":"测试",'
          '"searchUrl":"http://a/search?q={{key}}@@char=gbk",'
          '"ruleBookInfo":{}}';

      String html;
      expect(() => html = htmlOf(src), returnsNormally);

      html = htmlOf(src);
      expect(html, isNotEmpty);
      expect(html, contains('hljs-attr'), reason: 'JSON 结构应着色');
    });

    test('含 @js: 规则的片段同时命中 Legado 与通用规则', () {
      const src = '@js:var result = {"a":1}';
      final html = htmlOf(src);

      expect(html, contains('hljs-regexp'), reason: '@js: 应被识别');
      expect(html, contains('hljs-keyword'), reason: 'var 应被识别');
    });

    test('空串与纯文本不崩溃', () {
      expect(() => htmlOf(''), returnsNormally);
      expect(() => htmlOf('plain text without any marker'), returnsNormally);
    });
  });
}
