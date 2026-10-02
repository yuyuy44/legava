/// EUC-KR 编解码测试
///
/// `charset` 2.0.1 的 `EucKRCodec` 把两张码表用反了（`utf8ToEucKr` 的 key
/// 其实是 EUC-KR 码、`eucKrToUtf8` 的 key 其实是 Unicode，两侧却分别按
/// Unicode / EUC-KR 码去查），结果：非 ASCII 字符 `encode` 返回**空**、
/// 8836 组双字节组合里 8827 组解错。所以 legava 自带一张**从本机 JDK 25
/// 导出**的码表（见 `euc_kr_table.dart`）。
///
/// 期望值全部按 JDK 25 实测（全量 73349 组 + 模糊 80020 组对拍 0 差异），
/// 不是从 EUC-KR 标准推的。
library;

import 'dart:convert';

import 'package:test/test.dart';
import 'package:legava/utils/app_charset.dart';
import 'package:legava/utils/euc_kr_codec.dart';
import 'package:legava/utils/url_encoder.dart';

void main() {
  final eucKr = AppCharset.getByName('EUC-KR', utf8)!;

  group('接入：取得到 EUC-KR 而不是 charset 包那份坏表', () {
    test('大小写与原项目 Charset.forName 一样不敏感', () {
      for (final name in [
        'EUC-KR',
        'euc-kr',
        'euckr',
        'euc_kr',
        'cseuckr',
        '5601',
        'ksc5601',
        'ks_c_5601-1987',
        'ksc5601-1987',
        'ksc_5601',
        'ksc5601_1987',
      ]) {
        expect(AppCharset.getByName(name, utf8)?.name, 'euc-kr', reason: name);
      }
    });

    test('cp949 / ms949 不顶替（JDK 里它们是 EUC-KR 的超集，另一张表）', () {
      expect(EucKrCodec.isEucKr('cp949'), isFalse);
      expect(EucKrCodec.isEucKr('ms949'), isFalse);
      expect(EucKrCodec.isEucKr('windows949'), isFalse);
      expect(EucKrCodec.isEucKr('korean'), isFalse);
    });

    test('GBK 仍然走 charset 包', () {
      expect(AppCharset.getByName('GBK', utf8)?.name, 'gbk');
    });
  });

  group('编码 —— 与原项目逐字节一致', () {
    test('韩文', () {
      expect(eucKr.encode('안녕하세요'), [
        0xBE,
        0xC8,
        0xB3,
        0xE7,
        0xC7,
        0xCF,
        0xBC,
        0xBC,
        0xBF,
        0xE4,
      ]);
      expect(eucKr.encode('한국'), [0xC7, 0xD1, 0xB1, 0xB9]);
      expect(eucKr.encode('한글'), [0xC7, 0xD1, 0xB1, 0xDB]);
      expect(eucKr.encode('가나다라마바사'), [
        0xB0,
        0xA1,
        0xB3,
        0xAA,
        0xB4,
        0xD9,
        0xB6,
        0xF3,
        0xB8,
        0xB6,
        0xB9,
        0xD9,
        0xBB,
        0xE7,
      ]);
    });

    test('希腊字母：charset 包对这些字符返回空，原项目是有码的', () {
      // Α Β Γ Δ Ε
      expect(eucKr.encode('ΑΒΓΔΕ'), [
        0xA5,
        0xC1,
        0xA5,
        0xC2,
        0xA5,
        0xC3,
        0xA5,
        0xC4,
        0xA5,
        0xC5,
      ]);
      // α β γ δ ε
      expect(eucKr.encode('αβγδε'), [
        0xA5,
        0xE1,
        0xA5,
        0xE2,
        0xA5,
        0xE3,
        0xA5,
        0xE4,
        0xA5,
        0xE5,
      ]);
    });

    test('汉字 / 假名 / 假名与韩字混排', () {
      expect(eucKr.encode('漢字'), [0xF9, 0xD3, 0xED, 0xAE]);
      expect(eucKr.encode('한글漢字かなカナ'), [
        0xC7,
        0xD1,
        0xB1,
        0xDB,
        0xF9,
        0xD3,
        0xED,
        0xAE,
        0xAA,
        0xAB,
        0xAA,
        0xCA,
        0xAB,
        0xAB,
        0xAB,
        0xCA,
      ]);
    });

    test('ASCII 直通', () {
      expect(eucKr.encode('abc'), [0x61, 0x62, 0x63]);
      expect(eucKr.encode('~'), [0x7E]);
    });

    test('符号区', () {
      expect(eucKr.encode('①'), [0xA8, 0xE7]);
      expect(eucKr.encode('○'), [0xA1, 0xDB]);
      expect(eucKr.encode('！'), [0xA3, 0xA1]);
      expect(eucKr.encode('ㄱ'), [0xA4, 0xA1]);
      expect(eucKr.encode('€'), [0xA2, 0xE6]);
    });

    test('不可映射的字符替换成 ?（JDK CharsetEncoder 默认 REPLACE）', () {
      // emoji：EUC-KR 只覆盖 BMP，必然不可映射
      expect(eucKr.encode('한\u{1F600}글'), [0xC7, 0xD1, 0x3F, 0xB1, 0xDB]);
      // 泰文同理
      expect(eucKr.encode('\u0E01'), [0x3F]);
      // £ ¥ ₩ ¢ 在 EUC-KR 里都没有
      expect(eucKr.encode('£¥₩¢'), [0x3F, 0x3F, 0x3F, 0x3F]);
    });

    test('NBSP(U+00A0) 不可映射', () {
      expect(eucKr.encode('가\u00A0나'), [0xB0, 0xA1, 0x3F, 0xB3, 0xAA]);
    });
  });

  group('解码 —— 边界规则照抄 JDK DoubleByte.Decoder', () {
    test('正常双字节', () {
      expect(eucKr.decode([0xC7, 0xD1, 0xB1, 0xB9]), '한국');
      expect(eucKr.decode([0xB0, 0xA1]), '가');
      // A1 A1 是 U+3000（表意空格），不是「不可映射」
      expect(eucKr.decode([0xA1, 0xA1]), '\u3000');
      expect(eucKr.decode([0xA1, 0xFE]), '\uFFE2');
    });

    test('单字节 0x00-0x7F 恒等，0x80-0xFF 全是 U+FFFD', () {
      expect(eucKr.decode([0x41, 0x7E]), 'A~');
      for (var b = 0x80; b <= 0xFF; b++) {
        expect(
          eucKr.decode([b]),
          '\uFFFD',
          reason: 'byte=0x${b.toRadixString(16)}',
        );
      }
    });

    test('结尾孤立的字节：只消耗 1 个字节，一个 U+FFFD', () {
      // A1 是合法首字节，但末尾没有第二字节
      expect(eucKr.decode([0x41, 0xA1]), 'A\uFFFD');
      // C9 / FE / FF 连首字节都不是
      expect(eucKr.decode([0xC9]), '\uFFFD');
      expect(eucKr.decode([0xFE]), '\uFFFD');
      expect(eucKr.decode([0xFF]), '\uFFFD');
    });

    test('b2 本身是首字节 -> 只吃掉 1 个字节（EUC-KR 独有的分支）', () {
      // A2 E9：0xE9 是首字节，所以 A2 单独替换，E9 再解一次又是一个替换字符
      expect(eucKr.decode([0xA2, 0xE9]), '\uFFFD\uFFFD');
      // 后面跟一个 ASCII 时看得更清楚
      expect(eucKr.decode([0xA2, 0xE9, 0x41]), '\uFFFD\uFFFD\u0041');
      // 首字节本身不是 lead（0xC9 / 0xFE / 0xAD 都不在 lead 集合里）同理
      expect(eucKr.decode([0xC9, 0xA1, 0x41]), '\uFFFD\uFFFD\u0041');
      expect(eucKr.decode([0xFE, 0xA1, 0x41]), '\uFFFD\uFFFD\u0041');
      expect(eucKr.decode([0xFF, 0xA1, 0x41]), '\uFFFD\uFFFD\u0041');
    });

    test('b2 在 0x80-0xA0 / 0xFF 且 b1 是首字节 -> 两个字节一起吃掉', () {
      expect(eucKr.decode([0xA1, 0x80, 0x41]), '\uFFFD\u0041');
      expect(eucKr.decode([0xA1, 0xA0, 0x41]), '\uFFFD\u0041');
      expect(eucKr.decode([0xA1, 0xFF, 0x41]), '\uFFFD\u0041');
    });

    test('b2 在 0x00-0x7F -> 只吃掉首字节，b2 留给下一轮', () {
      expect(eucKr.decode([0xA1, 0x7F, 0x41]), '\uFFFD\u007F\u0041');
      expect(eucKr.decode([0xA1, 0x00, 0x41]), '\uFFFD\u0000\u0041');
    });

    test('乱序韩文仍能解出可映射的部分', () {
      // 前 4 字节是 '한글'，后面 A2 E9 是两个替换字符
      expect(
        eucKr.decode([0xC7, 0xD1, 0xB1, 0xDB, 0xA2, 0xE9]),
        '한글\uFFFD\uFFFD',
      );
    });
  });

  group('往返：现实文本编解码后回到原文', () {
    test('韩语书源常见文本', () {
      for (final s in [
        '안녕하세요',
        '제1장. 별이 빛나는 밤에',
        '검색 결과: 총 1,234건 (1/124 페이지)',
        '주소: 서울특별시 강남구 테헤란로 123, 4층',
      ]) {
        expect(eucKr.decode(eucKr.encode(s)), s, reason: s);
      }
    });
  });

  group('URL 编码走 EUC-KR（待办 25-C 的实际调用点）', () {
    test('queryEncode', () {
      expect(UrlEncoder.queryEncode('한국', 'EUC-KR'), '%C7%D1%B1%B9');
      // 'Α' 是 charset 包返回空的字符，评审文档里记的正是 %A5%C1
      expect(UrlEncoder.queryEncode('Α', 'EUC-KR'), '%A5%C1');
      expect(
        UrlEncoder.queryEncode('한\u{1F600}글', 'EUC-KR'),
        '%C7%D1%3F%B1%DB',
      );
    });

    test('javaUrlEncode', () {
      expect(UrlEncoder.javaUrlEncode('한국', 'EUC-KR'), '%C7%D1%B1%B9');
    });

    test('空格：queryEncode 是 %20，javaUrlEncode 是 +', () {
      expect(UrlEncoder.queryEncode('a b', 'EUC-KR'), 'a%20b');
      expect(UrlEncoder.javaUrlEncode('a b', 'EUC-KR'), 'a+b');
    });
  });
}
