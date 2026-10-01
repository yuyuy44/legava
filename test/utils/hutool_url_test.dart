/// hutool URL 工具测试 —— `URLEncodeUtil.encodeQuery` 与 `URLDecoder.decodeForPath`
///
/// 这两个函数在原项目里分别对应：
/// - `String.encodeURI()`（StringExtensions.kt:142）：EPUB 资源路径
///   （EpubFile.kt:244-246 在交给 URI 解析**之前**先把中文/空格百分号编码）
/// - `WebDav.kt:191/201` 的 `URLDecoder.decodeForPath(href, UTF-8)`
///
/// legava 之前两处都用 `Uri.encodeComponent` / `Uri.decodeComponent` 顶替，
/// 结果都不对：前者会把 `'` `!` `*` `(` `)` `~` 也编码掉（甚至不影响 EPUB 能否
/// 打开，只是资源路径对不上），后者遇到不合规的 `%` 会抛 ArgumentError 让
/// WebDAV 列表整个失败。
///
/// 期望值全部取自 **JDK 25 + hutool-core 5.8.22 实测**（对拍脚本按行跑
/// `URLEncodeUtil.encodeQuery` / `URLDecoder.decodeForPath`，36917 组 + 5692 组
/// 定向不合规用例，`hutoolEncodeQuery` 0 差异）。
///
/// 已知偏差见 [hutoolDecodeForPath 的注释]：不合规 UTF-8 的替换**粒度**与 JDK
/// 不同（JDK 按序列替换，Dart `allowMalformed` 逐字节替换），本文件里相关用例
/// 只断言"不抛异常 + 不含原始 %XX"，不锁死替换字符的个数。
library;

import 'package:legava/utils/url_encoder.dart';
import 'package:test/test.dart';

void main() {
  group('hutoolEncodeQuery —— URLEncodeUtil.encodeQuery（String.encodeURI）', () {
    test('unreserved 与 sub-delims 原样保留', () {
      expect(UrlEncoder.hutoolEncodeQuery('abcXYZ019-._~'), 'abcXYZ019-._~');
      expect(UrlEncoder.hutoolEncodeQuery(r"!$&'()*+,;="), r"!$&'()*+,;=");
      // RFC3986.QUERY = PCHAR ∪ "/?"，PCHAR = unreserved ∪ sub-delims ∪ ":@"
      expect(UrlEncoder.hutoolEncodeQuery(':@/?'), ':@/?');
      expect(UrlEncoder.hutoolEncodeQuery('query?a=1&b=2'), 'query?a=1&b=2');
      expect(UrlEncoder.hutoolEncodeQuery('a=b;c=d'), 'a=b;c=d');
      expect(UrlEncoder.hutoolEncodeQuery('a+b'), 'a+b');
    });

    test('空格编码为 %20（不是 +）', () {
      expect(UrlEncoder.hutoolEncodeQuery('a b c'), 'a%20b%20c');
      expect(
        UrlEncoder.hutoolEncodeQuery('OEBPS/chapter 01.xhtml#top'),
        'OEBPS/chapter%2001.xhtml%23top',
      );
    });

    test("保留 ' 但编码 # [ ] % 等（这是与 AnalyzeUrl.queryEncoder 的关键区别）", () {
      // queryEncoder 的安全集里有 % [ ] ^ \` { | }，没有 '
      expect(
        UrlEncoder.hutoolEncodeQuery(r'#[]%^`{}|\"<>\\'),
        '%23%5B%5D%25%5E%60%7B%7D%7C%5C%22%3C%3E%5C%5C',
      );
    });

    test('非 ASCII 按 UTF-8 编码为大写 %XX', () {
      expect(
        UrlEncoder.hutoolEncodeQuery('中文测试'),
        '%E4%B8%AD%E6%96%87%E6%B5%8B%E8%AF%95',
      );
      expect(UrlEncoder.hutoolEncodeQuery('\u{1F600}emoji'), '%F0%9F%98%80emoji');
      expect(UrlEncoder.hutoolEncodeQuery('é'), '%C3%A9');
    });

    test('已有的 % 会被再编码成 %25（不做幂等判断）', () {
      expect(UrlEncoder.hutoolEncodeQuery('%E4%B8%AD'), '%25E4%25B8%25AD');
      expect(UrlEncoder.hutoolEncodeQuery('%'), '%25');
      expect(UrlEncoder.hutoolEncodeQuery('%%'), '%25%25');
      expect(UrlEncoder.hutoolEncodeQuery('50%'), '50%25');
      expect(UrlEncoder.hutoolEncodeQuery('%7E'), '%257E');
      expect(
        UrlEncoder.hutoolEncodeQuery('path/to/file%20name.txt'),
        'path/to/file%2520name.txt',
      );
    });

    test('空串', () {
      expect(UrlEncoder.hutoolEncodeQuery(''), '');
    });
  });

  group('hutoolDecodeForPath —— URLDecoder.decodeForPath（WebDav.kt）', () {
    test('正常解码，且 + 不解成空格（isPlusToSpace = false）', () {
      expect(UrlEncoder.hutoolDecodeForPath('a b c'), 'a b c');
      expect(UrlEncoder.hutoolDecodeForPath('a+b'), 'a+b');
      expect(UrlEncoder.hutoolDecodeForPath('%E4%B8%AD'), '中');
      expect(UrlEncoder.hutoolDecodeForPath('%e4%b8%ad'), '中');
      expect(UrlEncoder.hutoolDecodeForPath('%C3%A9'), 'é');
      expect(UrlEncoder.hutoolDecodeForPath('%E4%B8%ADabc'), '中abc');
      expect(UrlEncoder.hutoolDecodeForPath('%E4%B8%AD%E6%96%87'), '中文');
      expect(UrlEncoder.hutoolDecodeForPath('%2F'), '/');
      expect(UrlEncoder.hutoolDecodeForPath('%7E'), '~');
      expect(UrlEncoder.hutoolDecodeForPath('%00'), '\u0000');
      expect(
        UrlEncoder.hutoolDecodeForPath('path/to/file%20name.txt'),
        'path/to/file name.txt',
      );
    });

    test('只解一遍：%25 -> %，不会继续解里面的 %XX', () {
      expect(UrlEncoder.hutoolDecodeForPath('%25'), '%');
      expect(UrlEncoder.hutoolDecodeForPath('%2525'), '%25');
    });

    test('不合规的 % 原样保留（Uri.decodeComponent 会抛 ArgumentError）', () {
      expect(UrlEncoder.hutoolDecodeForPath('%zz'), '%zz');
      expect(UrlEncoder.hutoolDecodeForPath('%4'), '%4');
      expect(UrlEncoder.hutoolDecodeForPath('a%4'), 'a%4');
      expect(UrlEncoder.hutoolDecodeForPath('%1'), '%1');
      expect(UrlEncoder.hutoolDecodeForPath('%G1'), '%G1');
      expect(UrlEncoder.hutoolDecodeForPath('x%2'), 'x%2');
      expect(UrlEncoder.hutoolDecodeForPath('%'), '%');
      expect(UrlEncoder.hutoolDecodeForPath('%%'), '%%');
      expect(UrlEncoder.hutoolDecodeForPath('50%'), '50%');
    });

    test('安全字符原样输出', () {
      expect(UrlEncoder.hutoolDecodeForPath('abcXYZ019-._~'), 'abcXYZ019-._~');
      expect(UrlEncoder.hutoolDecodeForPath(r"!$&'()*+,;="), r"!$&'()*+,;=");
      expect(UrlEncoder.hutoolDecodeForPath(':@/?'), ':@/?');
    });

    test('空串', () {
      expect(UrlEncoder.hutoolDecodeForPath(''), '');
    });

    test('不合规 UTF-8 不抛异常，产出替换字符', () {
      // 单个 %FF：JDK 与 Dart 都出 1 个 U+FFFD
      expect(UrlEncoder.hutoolDecodeForPath('%FF'), '\uFFFD');
      // 下面是**已知偏差**的两类：JDK 按"最大子部分"整段替换（%ED%A0%BD 出
      // 1 个、%E0%80 出 2 个），Dart 的 allowMalformed 逐字节替换（分别出 3 个
      // 和 2 个）。这里只断言"不抛异常 + 不含原始 %XX"，不锁死个数，
      // 免得把偏差固化成"正确"的期望值。
      for (final s in ['%ED%A0%BD', '%E0%80', 'a%E4%B8']) {
        final out = UrlEncoder.hutoolDecodeForPath(s);
        expect(out.contains('%'), isFalse, reason: '$s -> $out');
        expect(out.isNotEmpty, isTrue, reason: s);
      }
    });

    test('与 hutoolEncodeQuery 往返一致（对安全集内的串）', () {
      for (final s in [
        'abcXYZ019-._~',
        r"!$&'()*+,;=",
        ':@/?',
        'a b c',
        '中文测试',
        '\u{1F600}emoji',
        'OEBPS/chapter 01.xhtml#top',
      ]) {
        // 注意：encode 会把 % 编成 %25，而 decode 只解一遍，所以对含 % 的串
        // 不往返；这里只覆盖不含 % 的。
        expect(UrlEncoder.hutoolDecodeForPath(UrlEncoder.hutoolEncodeQuery(s)), s,
            reason: '往返: $s');
      }
    });
  });
}
