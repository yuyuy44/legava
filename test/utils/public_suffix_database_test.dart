import 'package:test/test.dart';
import 'package:legava/utils/java_idn.dart';
import 'package:legava/utils/public_suffix_database.dart';

/// 期望值全部来自 JDK 25 + okhttp 5.3.2 的实测输出（对拍脚本见
/// 待办 28 记录：46819 + 27989 组，`getEffectiveTldPlusOne` 0 差异）。
void main() {
  group('JavaIdn.toUnicode', () {
    test('ASCII 标签原样返回', () {
      expect(JavaIdn.toUnicode('www.google.com'), 'www.google.com');
      expect(JavaIdn.toUnicode('EXAMPLE.COM'), 'EXAMPLE.COM');
      expect(JavaIdn.toUnicode('xn--'), 'xn--');
    });

    test('非 ASCII 标签原样返回（nameprep 省略不影响结果）', () {
      expect(JavaIdn.toUnicode('中国.example.com'), '中国.example.com');
      expect(JavaIdn.toUnicode('日本.jp'), '日本.jp');
    });

    test('punycode 标签解码为 Unicode', () {
      expect(JavaIdn.toUnicode('xn--fiqs8s'), '中国');
      expect(JavaIdn.toUnicode('www.xn--fiqs8s'), 'www.中国');
      expect(JavaIdn.toUnicode('xn--55qx5d.cn'), '公司.cn');
      expect(JavaIdn.toUnicode('xn--p1ai'), 'рф');
      expect(JavaIdn.toUnicode('xn--1lqs71d'), '東京');
      expect(JavaIdn.toUnicode('xn--3bst00m'), '集团');
      expect(JavaIdn.toUnicode('xn--80ao21a.com'), 'қаз.com');
      expect(JavaIdn.toUnicode('xn--andy-ira.no'), 'andøy.no');
    });

    test('ACE 前缀大小写不敏感', () {
      expect(JavaIdn.toUnicode('XN--FIQS8S'), '中国');
      expect(JavaIdn.toUnicode('www.XN--FIQS8S'), 'www.中国');
    });

    test('root label 返回 "."', () {
      expect(JavaIdn.toUnicode('.'), '.');
      expect(JavaIdn.toUnicode('。'), '.');
    });

    test('结尾的点保留', () {
      expect(JavaIdn.toUnicode('example.com.'), 'example.com.');
      expect(JavaIdn.toUnicode('www.'), 'www.');
    });

    test('解码失败时返回原标签', () {
      // xn--0 / xn--a 解出来不是合法域名，Java 侧同样原样返回
      expect(JavaIdn.toUnicode('xn--0'), 'xn--0');
      expect(JavaIdn.toUnicode('xn--a'), 'xn--a');
    });
  });

  group('punycode', () {
    test('编解码 round-trip', () {
      for (final s in [
        '中国',
        '公司',
        'рф',
        '東京',
        'andøy',
        'bücher',
        '中国a',
        'a',
        'ab',
      ]) {
        final encoded = JavaIdn.punycodeEncode(s);
        expect(JavaIdn.punycodeDecode(encoded), s, reason: s);
      }
    });

    test('与已知 punycode 值一致', () {
      expect(JavaIdn.punycodeEncode('中国'), 'fiqs8s');
      expect(JavaIdn.punycodeEncode('公司'), '55qx5d');
      expect(JavaIdn.punycodeEncode('рф'), 'p1ai');
      expect(JavaIdn.punycodeDecode('fiqs8s'), '中国');
      expect(JavaIdn.punycodeDecode('bcher-kva'), 'bücher');
    });
  });

  group('PublicSuffixDatabase.getEffectiveTldPlusOne', () {
    String? tld(String d) => PublicSuffixDatabase.getEffectiveTldPlusOne(d);

    test('普通域名', () {
      expect(tld('www.google.com'), 'google.com');
      expect(tld('google.com'), 'google.com');
      expect(tld('a.b.c'), 'b.c');
      expect(tld('a.b.c.d.e.f.g.h.example.com'), 'example.com');
    });

    test('域名本身是公共后缀时返回 null', () {
      expect(tld('com'), isNull);
      expect(tld('localhost'), isNull);
      expect(tld('mymacbook'), isNull);
      expect(tld('co.uk'), isNull);
      expect(tld('blogspot.com'), isNull);
      expect(tld('*.bd'), isNull);
      expect(tld('a'), isNull);
      expect(tld('www'), isNull);
    });

    test('多级后缀', () {
      expect(tld('www.biquge.com.cn'), 'biquge.com.cn');
      expect(tld('www.example.co.uk'), 'example.co.uk');
      expect(tld('x.y.z.co.uk'), 'z.co.uk');
      expect(tld('a.b.c.bd'), 'b.c.bd');
    });

    test('大小写敏感（规则表是小写，大写主机匹配不上）', () {
      expect(tld('WWW.Example.COM'), 'Example.COM');
      expect(tld('Example.Co.UK'), 'Co.UK');
    });

    test('结尾的点', () {
      expect(tld('example.com.'), 'example.com');
    });

    test('通配规则', () {
      // *.compute.amazonaws.com 意味着公共后缀是 <label>.compute.amazonaws.com
      expect(
        tld('foo.bar.compute.amazonaws.com'),
        'foo.bar.compute.amazonaws.com',
      );
      expect(tld('a.b.example.s3.amazonaws.com'), 'example.s3.amazonaws.com');
      expect(
        tld('x.y.s3.dualstack.us-east-1.amazonaws.com'),
        'y.s3.dualstack.us-east-1.amazonaws.com',
      );
      expect(tld('foo.bar.cloudfront.net'), 'bar.cloudfront.net');
      expect(tld('d123.cloudfront.net'), 'd123.cloudfront.net');
    });

    test('例外规则（!city.kobe.jp 一类）', () {
      expect(tld('city.kobe.jp'), 'city.kobe.jp');
      expect(tld('www.city.kobe.jp'), 'city.kobe.jp');
      expect(tld('a.b.city.kobe.jp'), 'city.kobe.jp');
      // kawasaki 只在 city 这个 label 上有例外，普通子域仍按通配规则处理
      expect(tld('a.b.c.kawasaki.jp'), 'b.c.kawasaki.jp');
    });

    test('punycode 主机按 Unicode 规则匹配', () {
      expect(tld('xn--fiqs8s'), isNull);
      expect(tld('www.xn--fiqs8s'), 'www.xn--fiqs8s');
      expect(tld('a.b.xn--fiqs8s'), 'b.xn--fiqs8s');
      expect(tld('xn--55qx5d.cn'), isNull);
      expect(tld('www.xn--55qx5d.cn'), 'www.xn--55qx5d.cn');
      expect(tld('a.b.xn--55qx5d.cn'), 'b.xn--55qx5d.cn');
      expect(tld('a.b.xn--1lqs71d'), 'b.xn--1lqs71d');
      expect(tld('xn--andy-ira.no'), isNull);
      expect(tld('www.xn--andy-ira.no'), 'www.xn--andy-ira.no');
    });

    test('空 label 抛异常（okhttp 是 ArrayIndexOutOfBoundsException）', () {
      // 原项目这里是 runCatching，抛异常后走兜底分支
      expect(() => tld('a..b'), throwsA(anything));
      expect(() => tld('.a.b'), throwsA(anything));
      expect(() => tld('...'), throwsA(anything));
      expect(() => tld('.'), throwsA(anything));
      expect(() => tld(''), throwsA(anything));
    });
  });
}
