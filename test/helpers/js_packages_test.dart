import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/helpers/js_bridge.dart';
import 'package:legava/helpers/js_packages.dart';
import 'package:legava/models/analyze_rule/analyze_rule_tool.dart';
import 'package:legava/utils/js_engine/js_engine_manager.dart';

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

  test('jsLib 与 Packages 在同一引擎可用', () async {
    // 发现页脚本常引用 jsLib 定义的变量/函数（如七猫源的 QM_TAGS），
    // 而 jsLib 本身也可能用 Packages.java.*。
    // 两者必须在**同一引擎**求值——SharedJsScope 会求值到另一个引擎，
    // 不同引擎不共享全局变量，会报 "ReferenceError: QM_TAGS is not defined"。
    const jsLib = r'''
      var QM_TAGS = {'男频': [['热门', '爽文:570']]};
      function qmTag(g, t) {
        var b = Packages.java.security.MessageDigest.getInstance('MD5')
            .digest(new Packages.java.lang.String('1').getBytes('UTF-8'));
        var h = '';
        for (var i = 0; i < b.length; i++) {
          var x = (b[i] & 0xff).toString(16);
          h += (x.length < 2 ? '0' : '') + x;
        }
        return 'tag:' + g + ':' + t + ':' + h;
      }
    ''';
    const script = r'''
      var s = [];
      QM_TAGS['男频'].forEach(function (g) {
        g[1].split(',').forEach(function (it) {
          var kv = it.split(':');
          s.push({title: kv[0], url: qmTag(1, kv[1])});
        });
      });
      JSON.stringify(s);
    ''';

    final source = BookSource();
    source.bookSourceUrl = 'https://example.com';
    source.jsLib = jsLib;

    final manager = await JsEngineManager.create();
    final engine = manager.createEngine('explore_test', source: source);
    final bridge = JsBridge(engine, jsExt: source);
    bridge.registerAllSync();
    JsPackages.registerTo(bridge);
    engine.evaluate(JsPackages.jsSource);
    engine.evaluate(jsLib);

    final r = engine.evaluate(script);
    expect(r.isError, false);
    // MD5('1') = c4ca4238a0b923820dcc509a6f75849b
    expect(
      r.stringResult,
      '[{"title":"爽文","url":"tag:1:570:c4ca4238a0b923820dcc509a6f75849b"}]',
    );
  });

  test('java.t2s / s2t：同步返回转换结果', () async {
    // 规则里同步调用 java.t2s(x)，必须是同步方法：
    // 若返回 Promise，String(...) 会得到空串，书名等字段全部为空。
    expect(await _js('String(java.t2s("繁體"))'), '繁体');
    expect(await _js('String(typeof java.t2s)'), 'function');
  });

  test('Elements.attr()：数组也能取属性', () async {
    // 书源普遍写作 n.attr('href')，其中 n 是 select() 的结果（Elements）。
    // 缺少该方***抛 "TypeError: not a function"，导致整条列表规则失败。
    const html =
        '<div class="item">'
        '<dl><dt><a href="/book/aaa.html">書名一</a></dt></dl></div>';
    final out = await _js(
      "var d = Packages.org.jsoup.Jsoup.parse('$html');"
      'var n = d.select("dl dt a[href^=/book/]");'
      'String(n.size()) + "|" + String(n.attr("href")) + "|" + String(n.text());',
    );
    expect(out, '1|/book/aaa.html|書名一');
  });

  test('属性选择器值未加引号也能匹配', () async {
    // 原项目 JSoup 对未加引号的属性值更宽容，
    // 底层库则要求加引号，需归一化。
    const html = '<a href="/book/aaa.html">x</a>';
    final n1 = await _js(
      "String(Packages.org.jsoup.Jsoup.parse('$html')"
      '.select("a[href^=/book/]").size())',
    );
    expect(n1, '1');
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
    const html =
        '<html><body>'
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

  test('@js: 返回数组可逐项取值', () async {
    // 书源常见写法：列表规则返回逐项 JSON 数组，再用 $.xxx 取值。
    // 曾因数组被当成单个元素、且 Map 内容时规则被当字面键，导致书名全空。
    const html =
        '<div class="item">'
        '<dl><dt><a href="/book/aaa.html">書名一</a><span>作者一</span></dt></dl>'
        '</div>'
        '<div class="item">'
        '<dl><dt><a href="/book/bbb.html">書名二</a><span>作者二</span></dt></dl>'
        '</div>';
    final rule = _rule();
    rule.setContent(html);

    const js =
        '@js:'
        'var d=Packages.org.jsoup.Jsoup.parse(String(result));'
        'var a=[];'
        'var bs=d.select(".item");'
        'for(var i=0;i<bs.size();i++){'
        '  var b=bs.get(i),n=b.select("dl dt a[href^=/book/]");'
        '  if(n.size()>0)a.push({name:String(n.text()),'
        '    author:String(b.select("dl dt span").text()),'
        '    bookUrl:String(n.attr("href"))});'
        '}'
        'for(var k=0;k<a.length;k++){a[k]=String(JSON.stringify(a[k]));}'
        'a;';

    final els = await rule.getElementsAsync(js);
    expect(els.length, 2);

    final name0 = await rule.getStringAsync(r'$.name', mContent: els[0]);
    final url1 = await rule.getStringAsync(r'$.bookUrl', mContent: els[1]);
    expect(name0, '書名一');
    expect(url1, '/book/bbb.html');
  });

  test('org.jsoup.Jsoup.connect：HEAD 测速链式调用可用', () async {
    // “明月书阁”的 checkLatency 直接用顶层 org.jsoup.Jsoup，
    // 并链式调用 method/timeout/ignoreHttpErrors/execute。
    // 同步引擎无法真正发 HTTP，但 API 必须存在且不抛异常，
    // 否则 checkLatency 的 results 为空，bhost() 取 host[0] 失败。
    final out = await _js(r'''
      var r = org.jsoup.Jsoup.connect('https://example.com')
        .method(org.jsoup.Connection.Method.HEAD)
        .timeout(10000)
        .ignoreHttpErrors(true)
        .execute();
      JSON.stringify({
        code: r.code(),
        status: r.statusCode(),
        url: r.url()
      });
    ''');
    final decoded = jsonDecode(out) as Map;
    // jsoupResponse() 真的会发一次同步 HEAD 到 example.com（见
    // js_packages.dart 的 pkgSyncHttp 映射），网络波动时 code 可能是
    // -1 / 403。断言固定 200 会让全量测试偶发失败；这里只验证链式
    // API 不抛异常、响应对象方法可用、url 正确回填。
    expect(decoded['code'], isA<int>());
    expect(decoded['status'], isA<int>());
    expect(decoded['url'], 'https://example.com');
  });

  test('Parser.unescapeEntities：数字实体（番茄漫画章节 JSON 场景）', () async {
    final out = await _js(r'''
      Packages.org.jsoup.parser.Parser.unescapeEntities(
        '{&#34;materials&#34;:{},&#34;skeleton&#34;:{&#34;data&#34;:[]}}', true)
    ''');
    expect(out, '{"materials":{},"skeleton":{"data":[]}}');
  });

  test('Parser.unescapeEntities：命名实体', () async {
    final out = await _js(r'''
      Packages.org.jsoup.parser.Parser.unescapeEntities('&quot;a&quot; &amp; &lt;b&gt;', true)
    ''');
    expect(out, '"a" & <b>');
  });

  test('Jsoup Elements 的辅助方法不可枚举（for-in 只遍历元素）', () async {
    // 书源普遍写 `for (i in elements) { elements[i].attr('href') }`。
    // 上游 Elements 是 Java 对象，for-in 只枚举元素；若把 size/get/select
    // 等辅助方法挂成可枚举属性，for-in 会遍历到函数，
    // `elements[i].attr` 立刻抛「... is not a function」。
    final out = await _js(r'''
      var a = org.jsoup.Jsoup.parse(
        '<ul class="nav"><li><a href="/1">一</a></li><li><a href="/2">二</a></li></ul>');
      var b = a.select('.nav li a');
      var keys = [];
      for (var i in b) { keys.push(i); }
      keys.join(',');
    ''');
    expect(out, '0,1');
  });

  test('Jsoup Element DOM 导航与属性', () async {
    final out = await _js(r'''
      var doc = org.jsoup.Jsoup.parse(
        '<div id="box" class="wrap">'
        + '<p class="a"><a href="/1">一</a></p>'
        + '<p class="b"><a href="/2">二</a></p></div>');
      var ps = doc.select('p');
      var first = ps.first();
      JSON.stringify({
        parentId: first.parent().id(),
        children: first.children().size(),
        nextClass: first.nextElementSibling().className(),
        prevSibling: first.previousElementSibling(),
        tag: first.tagName(),
        hasClass: first.hasAttr('class'),
        data: first.data(),
        html: ps.html().indexOf('href') >= 0,
        outerHtml: ps.outerHtml().indexOf('<p') >= 0,
        absUrlType: typeof ps.absUrl('href'),
        selectChain: ps.select('a').size()
      });
    ''');
    final v = jsonDecode(out) as Map<String, dynamic>;
    expect(v['parentId'], 'box');
    expect(v['children'], 1);
    expect(v['nextClass'], 'b');
    expect(v['prevSibling'], null);
    expect(v['tag'], 'p');
    expect(v['hasClass'], true);
    expect(v['data'], '一');
    expect(v['html'], true);
    expect(v['outerHtml'], true);
    expect(v['absUrlType'], 'string');
    expect(v['selectChain'], 2);
  });
}
