import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/rss_source.dart';
import 'package:legava/ui/rss/read/read_rss_view_model.dart';
import 'package:legava/ui/rss/read/rss_webview_java_bridge.dart';

/// 订阅源启动页 / preloadJs / java 桥内联
void main() {
  group('injectStartJs（对应上游 loadStartHtml）', () {
    test('注入到 </body> 之前', () {
      const html = '<html><body><p>x</p></body></html>';
      final result = ReadRssViewModel.injectStartJs(html, 'console.log(1)');
      expect(result, contains('<script>console.log(1)</script>'));
      expect(
        result.indexOf('<script>'),
        lessThan(result.indexOf('</body>')),
      );
    });

    test('大写 </BODY> 同样识别', () {
      const html = '<HTML><BODY>x</BODY></HTML>';
      final result = ReadRssViewModel.injectStartJs(html, 'a()');
      expect(result.indexOf('<script>a()</script>'), lessThan(
        result.indexOf('</BODY>'),
      ));
    });

    test('没有 body 时追加到末尾；startJs 为空则原样返回', () {
      expect(
        ReadRssViewModel.injectStartJs('<div>x</div>', 'a()'),
        '<div>x</div><script>a()</script>',
      );
      expect(ReadRssViewModel.injectStartJs('<div>x</div>', null), '<div>x</div>');
      expect(ReadRssViewModel.injectStartJs('<div>x</div>', '  '), '<div>x</div>');
    });
  });

  group('injectIntoHtml（对应上游 hasPreloadJs 注入 JS_URL）', () {
    const shim = 'var __shim = 1;';

    test('shim 与 preloadJs 插在 <head> 之后', () {
      const html = '<html><head><title>t</title></head><body>x</body></html>';
      final result = RssWebViewJavaBridge.injectIntoHtml(
        html,
        shim: shim,
        preloadJs: 'init()',
      );
      final headEnd = result.indexOf('<head>') + '<head>'.length;
      expect(result.substring(headEnd), startsWith('<script>$shim</script>'));
      expect(result, contains('<script>init()</script>'));
      // 页面自身的 head 内容仍在
      expect(result, contains('<title>t</title>'));
    });

    test('未配置 preloadJs 只注入 shim', () {
      final result = RssWebViewJavaBridge.injectIntoHtml(
        '<html><head></head><body></body></html>',
        shim: shim,
      );
      expect(result, contains('<script>$shim</script>'));
      expect(result, isNot(contains('<script></script>')));
    });

    test('没有 <head> 时前置', () {
      final result = RssWebViewJavaBridge.injectIntoHtml(
        '<div>x</div>',
        shim: shim,
      );
      expect(result, startsWith('<script>$shim</script>'));
    });
  });

  group('shimCode / sourceJsonOf', () {
    test('tag 中的引号被转义', () {
      final code = RssWebViewJavaBridge.shimCode(tag: "a'b");
      expect(code, isNot(contains("'a'b'")));
      expect(code, contains(r"a\'b"));
    });

    test('source 对象带 getKey/getTag 方法', () {
      final source = RssSource(
        sourceUrl: 'https://example.com/rss',
        sourceName: '示例源',
      );
      final json = RssWebViewJavaBridge.sourceJsonOf(source);
      expect(json, contains("sourceUrl:'https://example.com/rss'"));
      expect(json, contains('getKey:function()'));
      expect(json, contains('getTag:function()'));
      expect(RssWebViewJavaBridge.sourceJsonOf(null), 'null');
    });
  });
}
