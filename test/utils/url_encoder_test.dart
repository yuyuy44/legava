/// UrlEncoder 测试
///
/// 覆盖的是原项目里**三套语义不同**的 URL 编码。legava 之前统一用
/// `Uri.encodeComponent` 顶替，三处结果都不对（不报错，只是静默给错结果）：
///
/// - [UrlEncoder.jsEncodeUri]：书源 JS 裸写 `encodeURI(x)` 走 Rhino 标准全局
///   函数（ECMAScript 语义），会保留 `;,/?:@&=+$#` 等保留字符。
/// - [UrlEncoder.javaUrlEncode]：`java.encodeURI(x[, enc])` /
///   `AnalyzeUrl.appendEncoded` 走 `java.net.URLEncoder`，空格 -> '+'。
/// - [UrlEncoder.queryEncode]：`AnalyzeUrl` 的 query 串走 hutool PercentCodec，
///   安全字符集很大（`+` `%` `=` `&` `/` `:` 等都保留），空格 -> `%20`。
///
/// 期望值全部按原项目对应实现逐字节核对过（中文用例的期望值内嵌在断言里，
/// 不依赖肉眼分辨字形）。
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/utils/url_encoder.dart';

void main() {
  group('jsEncodeUri —— ECMAScript encodeURI 语义', () {
    test('空格编码为 %20', () {
      expect(UrlEncoder.jsEncodeUri('Hello World'), 'Hello%20World');
    });

    test('保留字符不编码（与 encodeComponent 的关键区别）', () {
      expect(
        UrlEncoder.jsEncodeUri(";,/?:@&=+\$-_.!~*'()#"),
        ";,/?:@&=+\$-_.!~*'()#",
      );
    });

    test('非保留字符与非 ASCII 编码为大写 %XX', () {
      expect(UrlEncoder.jsEncodeUri('中文'), '%E4%B8%AD%E6%96%87');
      expect(
        UrlEncoder.jsEncodeUri('%"<>[\\]^`{|}'),
        '%25%22%3C%3E%5B%5C%5D%5E%60%7B%7C%7D',
      );
    });

    test('完整 URL 只编码路径/查询里的非保留字符', () {
      expect(
        UrlEncoder.jsEncodeUri('https://example.com/搜索?q=新阅&b=1'),
        'https://example.com/%E6%90%9C%E7%B4%A2?q=%E6%96%B0%E9%98%85&b=1',
      );
    });
  });

  group('jsDecodeUri —— ECMAScript decodeURI 语义', () {
    test('只解 encodeURI 会编码的字符，保留字符保持 %XX', () {
      // ; / # A 都在 encodeURI 的保留集内 -> 不解码（这是与 Uri.decodeComponent
      // 的关键区别：后者对应 JS 的 decodeURIComponent，会全部解开）
      expect(UrlEncoder.jsDecodeUri('%3B'), '%3B');
      expect(UrlEncoder.jsDecodeUri('%2F'), '%2F');
      expect(UrlEncoder.jsDecodeUri('%23'), '%23');
      expect(UrlEncoder.jsDecodeUri('%41'), '%41');
    });

    test('非保留字符正常解码', () {
      expect(UrlEncoder.jsDecodeUri('%20'), ' ');
      expect(UrlEncoder.jsDecodeUri('%25'), '%');
      expect(UrlEncoder.jsDecodeUri('%E4%B8%AD'), '中');
      expect(UrlEncoder.jsDecodeUri('a%3Bb%20c'), 'a%3Bb c');
    });

    test('与 jsEncodeUri 往返一致', () {
      for (final s in [
        'https://a.com/p?q=1&b=2#f',
        "a;b,c/d?e:f@g&h=i+j\$k",
        "a'b(c)d*e!f~g-h_i.j",
        '中文 空格',
        '%',
        'a%20b',
        '',
        ';,/?:@&=\$#',
      ]) {
        expect(UrlEncoder.jsDecodeUri(UrlEncoder.jsEncodeUri(s)), s,
            reason: '往返: $s');
      }
    });
  });

  group('javaUrlEncode —— java.net.URLEncoder 语义', () {
    test('空格编码为 +（不是 %20）', () {
      expect(UrlEncoder.javaUrlEncode('a b'), 'a+b');
    });

    test('只保留 - _ . * 与字母数字', () {
      expect(UrlEncoder.javaUrlEncode('abc-_. *XYZ123'), 'abc-_.+*XYZ123');
      // ~ ! ' ( ) 在 Java 实现里都要编码（Uri.encodeComponent 会保留）
      expect(UrlEncoder.javaUrlEncode("a~b'c(d)"), 'a%7Eb%27c%28d%29');
      expect(UrlEncoder.javaUrlEncode('a!b'), 'a%21b');
    });

    test('按字符集编码：GBK 与 UTF-8 结果不同', () {
      expect(UrlEncoder.javaUrlEncode('中文'), '%E4%B8%AD%E6%96%87');
      expect(UrlEncoder.javaUrlEncode('中文', 'GBK'), '%D6%D0%CE%C4');
    });

    test('空串', () {
      expect(UrlEncoder.javaUrlEncode(''), '');
    });
  });

  group('javaUrlDecode —— java.net.URLDecoder 语义', () {
    test('+ 解码为空格（Uri.decodeComponent 不会）', () {
      expect(UrlEncoder.javaUrlDecode('a+b'), 'a b');
    });

    test('按字符集解码', () {
      expect(UrlEncoder.javaUrlDecode('%D6%D0%CE%C4', 'GBK'), '中文');
      expect(UrlEncoder.javaUrlDecode('%E4%B8%AD%E6%96%87'), '中文');
    });
  });

  group('queryEncode —— 原项目 AnalyzeUrl.queryEncoder（hutool）', () {
    test('中文编码为大写 %XX', () {
      expect(UrlEncoder.queryEncode('q=小说'), 'q=%E5%B0%8F%E8%AF%B4');
    });

    test('空格编码为 %20，且 + % = & 是安全字符', () {
      expect(UrlEncoder.queryEncode('a b'), 'a%20b');
      expect(UrlEncoder.queryEncode('a+b'), 'a+b');
      expect(UrlEncoder.queryEncode('a%20b'), 'a%20b');
      expect(UrlEncoder.queryEncode('a=b&c=d'), 'a=b&c=d');
    });

    test('/ : ; ? @ [ ] 是安全字符', () {
      expect(UrlEncoder.queryEncode('a/b:c;d?e@f[g]'), 'a/b:c;d?e@f[g]');
    });

    test('安全集外的字符要编码', () {
      expect(UrlEncoder.queryEncode('a"b'), 'a%22b');
    });

    test('按书源声明的字符集编码', () {
      expect(UrlEncoder.queryEncode('q=中文', 'GBK'), 'q=%D6%D0%CE%C4');
    });
  });

  group('不可映射字符 —— JDK CharsetEncoder 的替换语义', () {
    // 期望值取自 JDK 25 实测（hutool PercentCodec 与 java.net.URLEncoder
    // 两条链路结果一致，逐字节核对）。
    //
    // Java 的 CharsetEncoder 默认 CodingErrorAction.REPLACE：目标字符集
    // 无法表示的字符被替换成 '?'（0x3F）。Dart 的 charset 包不走 REPLACE，
    // 会把不可映射字符编成 GBK 替换符 0xA7F6（代理对还踩到包内 bug，
    // 只写出低字节 0xF6），与原项目不同——不加这一层，GBK / Shift_JIS
    // 书源在关键词里出现 emoji、CJK 扩展 B 等字符时会发出错误字节。

    test('GBK 无法表示的字符替换为 %3F', () {
      // emoji、泰文、CJK 扩展 B 都不在 GBK 里
      expect(UrlEncoder.queryEncode('\u{1F600}', 'GBK'), '%3F');
      expect(UrlEncoder.javaUrlEncode('\u{1F600}', 'GBK'), '%3F');
      expect(UrlEncoder.queryEncode('\u0E01', 'GBK'), '%3F');
      expect(UrlEncoder.queryEncode('\u{20B9F}', 'GBK'), '%3F');
    });

    test('可映射与不可映射字符混排', () {
      expect(UrlEncoder.queryEncode('中\u{1F600}文', 'GBK'), '%D6%D0%3F%CE%C4');
      expect(UrlEncoder.javaUrlEncode('中\u{1F600}文', 'GBK'), '%D6%D0%3F%CE%C4');
      expect(UrlEncoder.queryEncode('中\u0E01文', 'GBK'), '%D6%D0%3F%CE%C4');
    });

    test('连续两个 emoji 各替换成一个 %3F', () {
      expect(UrlEncoder.queryEncode('\u{1F600}\u{1F601}', 'GBK'), '%3F%3F');
      expect(UrlEncoder.queryEncode('\u{1F600}\u{1F601}', 'Shift_JIS'), '%3F%3F');
    });

    test('Shift_JIS 同样替换', () {
      expect(UrlEncoder.queryEncode('\u{1F600}', 'Shift_JIS'), '%3F');
      expect(UrlEncoder.javaUrlEncode('中\u{1F600}文', 'Shift_JIS'), '%92%86%3F%95%B6');
    });

    test('U+E7B3 在 GBK 里是合法映射，不能被误替换', () {
      // U+E7B3 正是 GBK 替换符 0xA7F6 对应的字符：它在 GBK 里**有**映射，
      // round-trip 判据此处必须判定为可映射，否则就是误伤。
      expect(UrlEncoder.queryEncode('\uE7B3', 'GBK'), '%A7%F6');
      expect(UrlEncoder.javaUrlEncode('\uE7B3', 'GBK'), '%A7%F6');
      // 但 Shift_JIS 没有这个映射 -> %3F
      expect(UrlEncoder.queryEncode('\uE7B3', 'Shift_JIS'), '%3F');
    });

    test('UTF-8 不受影响（UTF-8 能表示全部字符）', () {
      expect(UrlEncoder.queryEncode('\u{1F600}'), '%F0%9F%98%80');
      expect(UrlEncoder.javaUrlEncode('\u{1F600}'), '%F0%9F%98%80');
      expect(UrlEncoder.queryEncode('中\u{1F600}文'), '%E4%B8%AD%F0%9F%98%80%E6%96%87');
    });

    test('GBK 可映射字符走快路径，结果不变', () {
      expect(UrlEncoder.queryEncode('中文', 'GBK'), '%D6%D0%CE%C4');
      expect(UrlEncoder.javaUrlEncode('中文', 'GBK'), '%D6%D0%CE%C4');
    });
  });
}
