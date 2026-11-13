import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/js_bridge.dart';
import 'package:legava/helpers/js_packages.dart';
import 'package:legava/utils/js_engine/js_engine_manager.dart';

import 'test_setup.dart';

/// P0-7：上游内置数据/常用书源引用的 Java 类补登记
///
/// 参考 LegadoTeam/legado app/src/main/assets/defaultData/
/// - httpTTS.json：javax.xml.bind.DatatypeConverter（JavaImporter）
/// - dictRules.json：com.jayway.jsonpath / org.jsoup.nodes.Element
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(setupDllPath);

  late JavascriptRuntimeHolder holder;
  setUpAll(() async {
    holder = await JavascriptRuntimeHolder.create();
  });
  tearDownAll(() => holder.dispose());

  String eval(String script) {
    final out = holder.engine.evaluate(script);
    expect(out, isNotNull);
    return out.toString();
  }

  group('javax.xml.bind.DatatypeConverter', () {
    test('printHexBinary / parseHexBinary 往返', () {
      expect(
        eval('''
          var dc = Packages.javax.xml.bind.DatatypeConverter;
          var b = new Packages.java.lang.String('Hi').getBytes('UTF-8');
          var hex = dc.printHexBinary(b);
          var back = dc.parseHexBinary(hex);
          JSON.stringify([hex, back[0], back[1]]);
        '''),
        '["4869",72,105]',
      );
    });

    test('printBase64Binary / parseBase64Binary 往返', () {
      expect(
        eval('''
          var dc = Packages.javax.xml.bind.DatatypeConverter;
          var b = new Packages.java.lang.String('Hi').getBytes('UTF-8');
          var s = dc.printBase64Binary(b);
          var back = dc.parseBase64Binary(s);
          JSON.stringify([s, back[0], back[1]]);
        '''),
        '["SGk=",72,105]',
      );
    });
  });

  group('java.lang.StringBuilder', () {
    test('append / insert / reverse / toString', () {
      expect(
        eval('''
          var sb = new Packages.java.lang.StringBuilder('ab');
          sb.append('c').append(4).insert(0, 'X');
          JSON.stringify([sb.toString(), sb.length(), sb.reverse().toString()]);
        '''),
        '["Xabc4",5,"4cbaX"]',
      );
    });
  });

  group('java.nio.charset.StandardCharsets', () {
    test('getBytes(charset) 与字符串编码等价', () {
      expect(
        eval('''
          var cs = Packages.java.nio.charset.StandardCharsets.UTF_8;
          var b1 = new Packages.java.lang.String('A').getBytes(cs);
          var b2 = new Packages.java.lang.String('A').getBytes('UTF-8');
          JSON.stringify([cs.name(), b1[0], b2[0]]);
        '''),
        '["UTF-8",65,65]',
      );
    });
  });

  group('java.util.regex.Pattern / Matcher', () {
    test('compile + find + group', () {
      expect(
        eval('''
          var P = Packages.java.util.regex.Pattern;
          var m = P.compile('(\\\\d+)-(\\\\w+)').matcher('a 12-ab b 34-cd');
          var out = [];
          while (m.find()) out.push(m.group(1) + ':' + m.group(2));
          JSON.stringify(out);
        '''),
        '["12:ab","34:cd"]',
      );
    });

    test('CASE_INSENSITIVE 与 replaceAll / quote', () {
      expect(
        eval('''
          var P = Packages.java.util.regex.Pattern;
          var m = P.compile('abc', P.CASE_INSENSITIVE).matcher('AbC');
          JSON.stringify([m.matches(), P.quote('a+b')]);
        '''),
        '[true,"a\\\\+b"]',
      );
    });
  });

  group('java.util.Calendar', () {
    test('getInstance / get / add', () {
      expect(
        eval('''
          var C = Packages.java.util.Calendar;
          var c = C.getInstance();
          c.setTimeInMillis(0);
          var y = c.get(C.YEAR);
          c.add(C.YEAR, 1);
          typeof y === 'number' && c.get(C.YEAR) === y + 1;
        '''),
        'true',
      );
    });
  });

  group('JavaImporter 对类对象按短名导入', () {
    test('new JavaImporter(Packages.a.b.C) 之后 with 里能取短名', () {
      expect(
        eval('''
          var aly = new JavaImporter(
            Packages.javax.xml.bind.DatatypeConverter,
            Packages.java.lang.StringBuilder
          );
          var out;
          with (aly) {
            var sb = new StringBuilder('x');
            out = String(DatatypeConverter.printHexBinary(
              new Packages.java.lang.String('A').getBytes('UTF-8')
            )) + ':' + sb.append('y').toString();
          }
          out;
        '''),
        '41:xy',
      );
    });
  });

  group('护栏：尚未移植的类仍明确报错', () {
    test('未登记类调用时报带类名的错误', () {
      expect(
        eval('''
          try {
            Packages.com.jayway.jsonpath.NotImplemented.parse('{}');
            'no-error';
          } catch (e) {
            String(e).indexOf('com.jayway.jsonpath.NotImplemented') >= 0;
          }
        '''),
        'true',
      );
    });
  });

  group('com.jayway.jsonpath（上游 coverRule / dictRules）', () {
    test('静态 read 与 parse/using 上下文', () {
      expect(
        eval(r'''
          var J = Packages.com.jayway.jsonpath.JsonPath;
          var C = Packages.com.jayway.jsonpath.Configuration;
          var O = Packages.com.jayway.jsonpath.Option;
          var doc = J.using(C.builder().options(O.SUPPRESS_EXCEPTIONS).build())
              .parse('{"data":{"list":[{"n":1},{"n":2}]}}');
          [
            J.read('{"a":{"b":7}}', '$.a.b') === 7,
            doc.read('$.data.list[*].n').length === 2,
            String(doc.read('$.data.list[*]')) === '[{"n":1},{"n":2}]',
            String(doc.read('$.data.empty[*]')) === '[]'
          ].join(',');
        '''),
        'true,true,true,true',
      );
    });

    test('递归下降 .. 与 JavaImporter 包导入', () {
      expect(
        eval(r'''
          var aly = new JavaImporter(Packages.com.jayway.jsonpath);
          var out;
          with (aly) {
            var doc = JsonPath.parse(
              '{"data":{"x":[{"pinyin":"a"},{"pinyin":"b"}]}}'
            );
            out = String(doc.read('$.data..x[*].pinyin'));
          }
          out;
        '''),
        '["a","b"]',
      );
    });
  });

  group('org.jsoup DOM 写桥（上游 dictRules 哔哩规则）', () {
    test('new Element / appendChild / attr / text / replaceWith', () {
      expect(
        eval(r'''
          var aly = new JavaImporter(
            Packages.org.jsoup.nodes.Element,
            Packages.org.jsoup.Jsoup,
            Packages.org.jsoup.select.Elements
          );
          var out;
          with (aly) {
            var doc = Jsoup.parse(
              '<div id="root"><a href="/v/1"><h3>标题</h3>正文</a></div>'
            );
            var link = doc.selectFirst('a');
            var h3 = link.selectFirst('h3');
            var H3 = new Element('h3')
                .appendChild(new Element('a')
                    .attr('href', link.attr('href')).text(h3.text()))
                .appendText('　');
            link.select('h3').remove();
            link.replaceWith(H3);
            out = doc.select('#root').html();
          }
          [
            out.indexOf('<h3>') >= 0,
            out.indexOf('href="/v/1"') >= 0,
            out.indexOf('标题') >= 0,
            out.indexOf('　') >= 0
          ].join(',');
        '''),
        'true,true,true,true',
      );
    });

    test('Elements.before / after / remove', () {
      expect(
        eval(r'''
          var doc = Packages.org.jsoup.Jsoup.parse(
            '<div><img src="x"><a href="y">A</a></div>'
          );
          doc.select('img').remove();
          doc.select('a').before('<br>');
          doc.select('a').after('　');
          var h = doc.html();
          [
            h.indexOf('<img') < 0,
            h.indexOf('<br>') >= 0,
            h.indexOf('href="y"') >= 0,
            h.indexOf('　') >= 0
          ].join(',');
        '''),
        'true,true,true,true',
      );
    });
  });
}

/// 复用一个 QuickJS 运行时（与 js_packages_java_compat_test 同款）
class JavascriptRuntimeHolder {
  JavascriptRuntimeHolder._(this.engine);

  final dynamic engine;

  static Future<JavascriptRuntimeHolder> create() async {
    final engine = JsEngineManager.createRuntime();
    final bridge = JsBridge(engine);
    JsPackages.registerTo(bridge);
    engine.evaluate(JsPackages.jsSource);
    return JavascriptRuntimeHolder._(engine);
  }

  void dispose() {
    try {
      (engine as dynamic).dispose();
    } catch (_) {
      // 忽略
    }
  }
}
