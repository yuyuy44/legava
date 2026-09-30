/// java.net.URL 移植（lib/utils/java_url.dart）的测试
///
/// 期望值全部取自 **JDK 25 实测**，不是从 RFC 推的。
/// 生成方式：tmp/UrlReal.java（复刻 NetworkUtils.kt:159-190 的 Kotlin 逻辑）
/// 输出基准，再与 Dart 侧逐条比对。
///
/// 之所以要自己实现 URL 解析而不用 dart:core 的 Uri，见 java_url.dart 的文档头。
/// 这里每一组都对应一个「Dart Uri 会算错、java.net.URL 不会」的具体差异。
library;

import 'package:test/test.dart';
import 'package:legava/utils/java_url.dart';
import 'package:legava/utils/string_extensions.dart';

/// 对应原项目 `URL(baseURL, relativePath).toString()`
String abs(String base, String rel) =>
    JavaUrl.resolve(JavaUrl.parse(base), rel).toExternalForm();

void main() {
  group('端口 —— 根绝对路径不能丢端口', () {
    // 这是移植版原先的真 bug：手工拼 `${scheme}://${host}$path` 把端口丢了
    test('带端口 + 根绝对路径', () {
      expect(
        abs('http://www.example.com:8080/book/1.html', '/chapter/2.html'),
        'http://www.example.com:8080/chapter/2.html',
      );
    });

    test('带端口 + 相对路径', () {
      expect(
        abs('http://www.example.com:8080/book/1.html', 'chapter/2.html'),
        'http://www.example.com:8080/book/chapter/2.html',
      );
    });

    test('带 userInfo + 端口', () {
      expect(
        abs('http://user:pw@a.com:8080/b/c.html', '/d.html'),
        'http://user:pw@a.com:8080/d.html',
      );
    });
  });

  group('dot-segment —— 不做 RFC 3986 的 remove_dot_segments', () {
    test('基准路径为空时 ../ 原样保留', () {
      // Dart Uri.resolve 会给 http://a.com/d.html，java.net.URL 不会
      expect(abs('http://a.com', '../d.html'), 'http://a.com/../d.html');
    });

    test('基准路径非空时 ../ 会被抵消', () {
      expect(abs('http://a.com/b/c.html', '../d.html'), 'http://a.com/d.html');
    });

    test('多级 ../ 只抵消到根为止', () {
      expect(
        abs('https://example.com/book/1.html', '../../2.html'),
        'https://example.com/../2.html',
      );
    });

    test('中间段里的 /../ 会被抵消', () {
      expect(
        abs('http://a.com/b/c.html', 'a/b/../c.html'),
        'http://a.com/b/a/c.html',
      );
    });

    test('常见的 ../chapter/ 正常抵消', () {
      expect(
        abs('http://www.example.com/book/1.html', '../chapter/2.html'),
        'http://www.example.com/chapter/2.html',
      );
    });
  });

  group('主机大小写 —— 只小写协议名，主机保留原样', () {
    test('大写主机不被小写化', () {
      // Dart Uri 会把主机小写化成 http://a.com/B/d.html
      expect(abs('http://A.COM/B/C.HTML', 'd.html'), 'http://A.COM/B/d.html');
    });
  });

  group('不百分号编码 —— 非 ASCII 与空格原样保留', () {
    test('中文路径', () {
      expect(abs('http://a.com', '中文.html'), 'http://a.com/中文.html');
    });

    test('路径含空格', () {
      expect(abs('http://a.com', 'a b.html'), 'http://a.com/a b.html');
    });
  });

  group('query-only / fragment-only / 空白', () {
    test('?page=2 的路径取基准路径去掉最后一段', () {
      // Dart Uri.resolve 给 https://example.com/book/index.html?page=2
      expect(
        abs('https://example.com/book/index.html', '?page=2'),
        'https://example.com/book/?page=2',
      );
    });

    test('#top 沿用基准路径', () {
      expect(
        abs('https://example.com/book/index.html', '#top'),
        'https://example.com/book/index.html#top',
      );
    });

    test('纯空白相对路径会继承基准的 query 和 fragment', () {
      expect(abs('http://a.com/b/c.html?q=1#f', '   '),
          'http://a.com/b/c.html?q=1#f');
      expect(abs('http://a.com', '   '), 'http://a.com');
    });

    test('空相对路径等于基准 URL 本身', () {
      expect(abs('http://a.com', ''), 'http://a.com');
    });
  });

  group('斜杠形态', () {
    test('协议相对 URL', () {
      expect(
        abs('https://example.com', '//cdn.example.com/img.jpg'),
        'https://cdn.example.com/img.jpg',
      );
    });

    test('只有两个斜杠', () {
      expect(abs('http://a.com', '//'), 'http:');
    });

    test('三个斜杠', () {
      expect(abs('http://a.com', '///b.com/d.html'), 'http:/b.com/d.html');
    });
  });

  group('原项目没有的 @js: / HTML 特判已移除', () {
    // 移植版原先对这两种输入返回空串；原项目 java.net.URL 会生成畸形 URL。
    // 新实现不抛异常，因此按原项目行为返回畸形 URL。
    test('@js:', () {
      expect(abs('http://a.com', '@js:1+1'), 'http://a.com/@js:1+1');
    });

    test('HTML 内容', () {
      expect(
        abs('http://a.com', '<!DOCTYPE html>'),
        'http://a.com/<!DOCTYPE html>',
      );
    });

    test('URL 选项部分不做切割', () {
      expect(
        abs('http://a.com', 'd.html,{"method":"POST"}'),
        'http://a.com/d.html,{"method":"POST"}',
      );
    });
  });

  group('未知协议 —— 抛 MalformedURLException', () {
    test('JavaScript: 大小写敏感，不会被 javascript 分支拦下', () {
      // startsWith("javascript") 大小写敏感，所以走到 URL 解析；
      // 协议名小写化后是 javascript，不在内置处理器表里 → 抛异常
      expect(
        () => JavaUrl.resolve(JavaUrl.parse('http://a.com'), 'JavaScript:alert(1)'),
        throwsA(isA<MalformedUrlException>()),
      );
    });

    test('合法但内置的协议能解析', () {
      expect(abs('http://a.com', 'ftp://f.com/x'), 'ftp://f.com/x');
      expect(abs('http://a.com', 'mailto:x@y.com'), 'mailto:x@y.com');
    });

    test('基准 URL 非法时 URL(String) 抛异常', () {
      expect(() => JavaUrl.parse('not a url'),
          throwsA(isA<MalformedUrlException>()));
      expect(() => JavaUrl.parse(''), throwsA(isA<MalformedUrlException>()));
    });
  });

  group('isAbsUrl / isDataUrl —— 原项目语义', () {
    test('isAbsUrl 大小写不敏感', () {
      expect('HTTP://C.COM/e.html'.isAbsUrl(), isTrue);
      expect('Https://c.com/x'.isAbsUrl(), isTrue);
      expect('http://c.com'.isAbsUrl(), isTrue);
      expect('ftp://c.com'.isAbsUrl(), isFalse);
      expect('HTTP://C.COM/e.html'.isAbsUrl(), isTrue);
    });

    test('isAbsUrl 返回 false 的情况', () {
      expect('ftp://c.com'.isAbsUrl(), isFalse);
      expect('//c.com/x'.isAbsUrl(), isFalse);
      expect('d.html'.isAbsUrl(), isFalse);
    });
  });

  group('JsURL 用到的字段（JsURL.kt:23-31）', () {
    // 原项目 JsURL 的 host / origin / pathname / searchParams 全部取自 java.net.URL。
    // 关键坑：URL.getPort() 未指定端口时是 **-1**，而 Dart 的 Uri.port 会返回
    // 默认端口（http=80 / https=443），用 JsURL.kt:24 的 `port > 0` 判据会算错。
    test('未指定端口时 port 是 -1，origin 不带端口', () {
      final u = JavaUrl.parse('http://a.com');
      expect(u.host, 'a.com');
      expect(u.port, -1);
      expect(u.toExternalForm(), 'http://a.com');
      // 对应 JsURL.kt:24-28 的判据
      expect(u.port > 0, isFalse);
    });

    test('https 默认端口 443 也不会被补上', () {
      final u = JavaUrl.parse('https://a.com/b');
      expect(u.port, -1);
      expect(u.port > 0, isFalse);
    });

    test('显式端口保留', () {
      final u = JavaUrl.parse('http://a.com:8080/b');
      expect(u.port, 8080);
      expect(u.port > 0, isTrue);
    });

    test('空端口（a.com:/b）按未指定处理', () {
      expect(JavaUrl.parse('http://a.com:/b').port, -1);
    });

    test('主机大小写保留、pathname 不规范化', () {
      final u = JavaUrl.parse('http://A.COM/b/../c.html');
      expect(u.host, 'A.COM');
      expect(u.path, '/b/../c.html');
    });

    test('query 为 null 时 searchParams 是 null（不是空 map）', () {
      expect(JavaUrl.parse('http://a.com/b').query, isNull);
      expect(JavaUrl.parse('http://a.com/b?q=1').query, 'q=1');
      // `?q`（无 =）时 query 非 null，但解析出来是空 map
      expect(JavaUrl.parse('http://a.com/b?q').query, 'q');
      // 只有 `?` 时 query 是空串，不是 null
      expect(JavaUrl.parse('http://a.com/b?').query, '');
    });

    test('mailto 这类 opaque 方案的 host 为空', () {
      final u = JavaUrl.parse('mailto:x@y.com');
      expect(u.host, '');
      expect(u.path, 'x@y.com');
      expect(u.toExternalForm(), 'mailto:x@y.com');
    });

    test('IPv6 主机带方括号', () {
      final u = JavaUrl.parse('http://[::1]:8080/b?q=1');
      expect(u.host, '[::1]');
      expect(u.port, 8080);
    });

    test('基线 URL 解析走 java.net.URL 语义', () {
      // JsURL.kt:17-19: URL(URL(baseUrl), url)
      final u = JavaUrl.resolve(
          JavaUrl.parse('http://a.com:8080/b/'), 'd.html?q=1');
      expect(u.host, 'a.com');
      expect(u.port, 8080);
      expect(u.path, '/b/d.html');
      expect(u.query, 'q=1');
    });
  });

  group('isAbsUrl / isDataUrl —— 原项目语义', () {
    test('isDataUrl 的正则是 ^data:.*?;base64, 而不是 [^;]+', () {
      // AppPattern.kt:15 —— `.*?` 允许中间出现分号，也允许 media type 为空
      expect('data:image/png;base64,iVBOR'.isDataUrl(), isTrue);
      expect('data:text/plain;charset=utf-8;base64,AAA'.isDataUrl(), isTrue);
      expect('data:;base64,AAA'.isDataUrl(), isTrue);
      // 没有 ;base64, 就不是 data URL
      expect('data:image/png,AAA'.isDataUrl(), isFalse);
      // 大小写敏感（原项目 dataUriRegex 没加 IGNORE_CASE）
      expect('DATA:image/png;base64,AAA'.isDataUrl(), isFalse);
    });
  });
}
