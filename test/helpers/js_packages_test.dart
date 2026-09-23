import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/models/analyze_rule/analyze_rule_tool.dart';
import 'test_setup.dart'; // setupDllPath

/// Rhino `Packages.java.*` 兼容层测试
///
/// 原项目用 Rhino，书源的 jsLib / 规则可直接调用 Java 类；
/// 本项目用 QuickJS，缺兼容层时这些书源会整块不可用。
/// 覆盖最常被用到的几类：MD5、Base64、Arrays、org.jsoup.Jsoup。
AnalyzeRule _rule() {
  final source = BookSource();
  source.bookSourceUrl = 'https://example.com';
  final rule = AnalyzeRule(source: source);
  rule
      .setContent('<html><body>doc</body></html>')
      .setBaseUrl('https://example.com');
  return rule;
}

Future<String> _js(String code) => _rule().getStringAsync('<js>$code</js>');

void main() {
  // 与其他 JS 引擎测试一致：先预加载 quickjs_c_bridge_plugin.dll。
  // 缺了它，`flutter test` 下引擎创建失败，用例会静默返回空串而非报错。
  setUpAll(setupDllPath);

  test('MessageDigest：MD5', () async {
    final out = await _js(r'''
      var b = Packages.java.security.MessageDigest.getInstance('MD5')
          .digest(new Packages.java.lang.String('abc').getBytes('UTF-8'));
      var h = '';
      for (var i = 0; i < b.length; i++) {
        var x = (b[i] & 0xff).toString(16);
        h += (x.length < 2 ? '0' : '') + x;
      }
      h;
    ''');
    expect(out, '900150983cd24fb0d6963f7d28e17f72');
  });

  test('Base64：编码与解码', () async {
    final enc = await _js(
      r"Packages.java.util.Base64.getEncoder().encodeToString(new Packages.java.lang.String('hello').getBytes('UTF-8'))",
    );
    expect(enc, 'aGVsbG8=');

    final dec = await _js(r'''
      var raw = Packages.java.util.Base64.getDecoder().decode('aGVsbG8=');
      String(new Packages.java.lang.String(raw, 'UTF-8'));
    ''');
    expect(dec, 'hello');
  });

  test('Arrays.copyOfRange', () async {
    final out = await _js(r'''
      var A = Packages.java.util.Arrays;
      String(A.copyOfRange([1,2,3,4,5], 1, 3).join(','));
    ''');
    expect(out, '2,3');
  });

  test('java.getString：按当前 result 求值规则', () async {
    const json = '{"update_time": 1700000000, "title": "书名X"}';
    final rule = _rule();
    rule.setContent(json);
    final out = await rule.evalJSAsync(
      r"java.getString('$.title') + '|' + java.getString('$.update_time')",
      result: json,
    );
    expect(out, '书名X|1700000000');
  });

  test('org.jsoup.Jsoup：解析并选择', () async {
    const html = '<html><body>'
        '<div class="shu_box"><div class="shu_xinxi"><h4>'
        '<a href="/novel/1/">书名A</a><small>作者A</small></h4></div></div>'
        '<div class="shu_box"><div class="shu_xinxi"><h4>'
        '<a href="/novel/2/">书名B</a><small>作者B</small></h4></div></div>'
        '</body></html>';
    final out = await _js(
      "var doc = Packages.org.jsoup.Jsoup.parse('"
          "${html.replaceAll("'", "\\'")}');"
          "var bs = doc.select('div.shu_box');"
          "var names = [];"
          "for (var i = 0; i < bs.size(); i++) {"
          "  var a = bs.get(i).select('div.shu_xinxi h4 a');"
          "  if (a.size() > 0) names.push(a.get(0).text() + '|' + a.get(0).attr('href'));"
          "}"
          "names.join(' , ');",
    );
    expect(out, '书名A|/novel/1/ , 书名B|/novel/2/');
  });
}
