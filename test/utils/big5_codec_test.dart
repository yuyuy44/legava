/// Big5 编解码测试
///
/// `charset` 包不支持 Big5（`Charset.getByName('BIG5')` 会静默回退 UTF-8），
/// 所以 legava 自带一张**从本机 JDK 25 导出**的码表（见 `big5_table.dart`）。
/// 期望值全部按 JDK 25 实测，不是从 Big5 标准推的。
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/utils/app_charset.dart';
import 'package:legava/utils/big5_codec.dart';
import 'package:legava/utils/url_encoder.dart';

void main() {
  final big5 = AppCharset.getByName('BIG5', utf8)!;

  group('接入：取得到 Big5 而不是回退 UTF-8', () {
    test('大小写与原项目 Charset.forName 一样不敏感', () {
      for (final name in ['BIG5', 'Big5', 'big5', 'csbig5']) {
        expect(AppCharset.getByName(name, utf8)?.name, 'big5', reason: name);
      }
    });

    test('Big5-HKSCS 不顶替（JDK 里它是另一张表）', () {
      expect(Big5Codec.isBig5('Big5-HKSCS'), isFalse);
    });

    test('GBK 仍然走 charset 包', () {
      expect(AppCharset.getByName('GBK', utf8)?.name, 'gbk');
    });
  });

  group('编码 —— 与原项目逐字节一致', () {
    test('常用繁体字', () {
      expect(big5.encode('中文'), [0xA4, 0xA4, 0xA4, 0xE5]);
      expect(big5.encode('台灣'), [0xA5, 0x78, 0xC6, 0x57]);
      expect(big5.encode('繁體'), [0xC1, 0x63, 0xC5, 0xE9]);
      expect(big5.encode('香港'), [0xAD, 0xBB, 0xB4, 0xE4]);
    });

    test('ASCII 直通', () {
      expect(big5.encode('abc'), [0x61, 0x62, 0x63]);
    });

    test('不可映射的字符替换成 ?（JDK CharsetEncoder 默认 REPLACE）', () {
      // emoji：Big5 只覆盖 BMP，必然不可映射
      expect(big5.encode('\u{1F600}'), [0x3F]);
      // 泰文同理
      expect(big5.encode('\u0E01'), [0x3F]);
      // 可映射与不可映射混排
      expect(big5.encode('中\u{1F600}文'), [0xA4, 0xA4, 0x3F, 0xA4, 0xE5]);
      expect(big5.encode('中\u0E01文'), [0xA4, 0xA4, 0x3F, 0xA4, 0xE5]);
    });
  });

  group('解码 —— 边界规则是实测出来的', () {
    test('正常双字节', () {
      expect(big5.decode([0xA4, 0xA4]), '中');
      expect(big5.decode([0xA4, 0xA4, 0xA4, 0xE5]), '中文');
    });

    test('非法 / 不可映射字节解成 U+FFFD', () {
      // 非 lead 的高位字节（0x80 不在 0xA1-0xF9）
      expect(big5.decode([0x80]), '\uFFFD');
      // lead 到末尾
      expect(big5.decode([0xA1]), '\uFFFD');
    });

    test('malformed2：首字节单独替换，尾字节留给下一轮', () {
      // A3 CD 在 JDK 里只消耗 1 字节，所以两字节输入解出两个 U+FFFD；
      // 而 `A3 CD 55` 解成「FFFD + 7084」，第二个是 CD 55 的解——不是两个替换字符。
      expect(big5.decode([0xA3, 0xCD]), '\uFFFD\uFFFD');
    });

    test('尾字节 0x80-0xA0 / 0xFF 会被吃掉', () {
      // 消耗 2 字节，只写一个 U+FFFD（不是两个）
      expect(big5.decode([0xA1, 0xFF]), '\uFFFD');
      expect(big5.decode([0xA4, 0x80]), '\uFFFD');
    });

    test('尾字节 0x00-0x3F / 0x7F 不被吃掉，留给下一轮', () {
      // A1 7F -> FFFD 007F
      expect(big5.decode([0xA1, 0x7F]), '\uFFFD\u007F');
    });
  });

  group('URL 编码走 Big5（待办 25-A 的实际调用点）', () {
    test('queryEncode', () {
      expect(UrlEncoder.queryEncode('中文', 'BIG5'), '%A4%A4%A4%E5');
      expect(UrlEncoder.queryEncode('台灣', 'BIG5'), '%A5%78%C6%57');
      expect(UrlEncoder.queryEncode('中\u{1F600}文', 'BIG5'), '%A4%A4%3F%A4%E5');
    });

    test('javaUrlEncode', () {
      expect(UrlEncoder.javaUrlEncode('中文', 'BIG5'), '%A4%A4%A4%E5');
      expect(UrlEncoder.javaUrlEncode('中\u{1F600}文', 'BIG5'), '%A4%A4%3F%A4%E5');
    });

    test('空格：queryEncode 是 %20，javaUrlEncode 是 +', () {
      expect(UrlEncoder.queryEncode('a b', 'BIG5'), 'a%20b');
      expect(UrlEncoder.javaUrlEncode('a b', 'BIG5'), 'a+b');
    });
  });
}
