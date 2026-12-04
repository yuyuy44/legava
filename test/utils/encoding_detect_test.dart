/// EncodingDetect 测试
///
/// 只覆盖 [EncodingDetect.getHtmlEncode] 的 `<meta>` charset 提取分支——
/// 它有真实调用点 `helpers/http/http_utils.dart`（网络响应字节 → 编码），
/// 是书源 HTML 解析的第一步，取错编码整页都是乱码。
///
/// **为什么只测这一支**：这些用例全部命中"提取成功就 return"，不碰
/// `CharsetDetector.autoDecode`（原生通道）。反过来，提取失败时会降级到
/// [EncodingDetect.getEncode]，其结果依赖原生通道是否可用，在本机测试里
/// 不确定，所以不断言。
///
/// 另覆盖 [EncodingDetect.getEncode] 的 BOM 分支：本地 TXT 的 UTF-16 BOM
/// 必须优先于 chardetng（它不识别 UTF-16），这是中文小说乱码的根因。
library;

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/utils/encoding_detect.dart';

void main() {
  /// 把 HTML 文本按「单字节」转成字节数组。
  ///
  /// 用例里的 HTML 全为 ASCII，`codeUnits` 即字节值；这也正是原实现
  /// `String.fromCharCodes(bytes)` 的处理方式——非 ASCII 字节会被当 Latin-1
  /// 码点，但 `<head>` / `<meta>` 这些标签都是 ASCII，不影响提取。
  Uint8List bytesOf(String html) => Uint8List.fromList(html.codeUnits);

  group('getHtmlEncode —— <meta> charset 提取', () {
    test('charset 属性的三种引号写法', () async {
      expect(
        await EncodingDetect.getHtmlEncode(
            bytesOf('<html><head><meta charset="UTF-8"></head></html>')),
        'UTF-8',
      );
      expect(
        await EncodingDetect.getHtmlEncode(
            bytesOf("<html><head><meta charset='gbk'></head></html>")),
        'GBK',
      );
      expect(
        await EncodingDetect.getHtmlEncode(
            bytesOf('<html><head><meta charset=big5></head></html>')),
        'BIG5',
      );
    });

    test('http-equiv="Content-Type" 形式', () async {
      expect(
        await EncodingDetect.getHtmlEncode(bytesOf(
          '<html><head><meta http-equiv="Content-Type" '
          'content="text/html; charset=gb2312"></head></html>',
        )),
        'GB2312',
      );
    });

    test('charset 直接写在 content 里（无空格）', () async {
      expect(
        await EncodingDetect.getHtmlEncode(bytesOf(
          '<html><head><meta http-equiv="content-type" '
          'content="text/html;charset=Shift_JIS"></head></html>',
        )),
        'SHIFT_JIS',
      );
    });

    test('标签大写：靠正则回退匹配', () async {
      // 第一步的 `indexOf('<head>')` 是大小写敏感的，匹配不到 <HEAD>；
      // 靠第二步 `<head[^>]*>.*?</head>`（caseSensitive: false）兜住。
      expect(
        await EncodingDetect.getHtmlEncode(
            bytesOf('<html><HEAD><meta charset="utf-8"></HEAD></html>')),
        'UTF-8',
      );
    });

    test('head 带属性：同样靠正则回退', () async {
      expect(
        await EncodingDetect.getHtmlEncode(bytesOf(
          '<html><head lang="zh"><meta charset="utf-8"></head></html>',
        )),
        'UTF-8',
      );
    });

    test('head 内 meta 之前还有别的标签', () async {
      expect(
        await EncodingDetect.getHtmlEncode(bytesOf(
          '<html><head><title>t</title><meta charset="utf-8"></head></html>',
        )),
        'UTF-8',
      );
    });

    test('返回统一大写', () async {
      // 网页里常写小写 utf-8，调用方（http_utils）按大写名找 Charset
      expect(
        await EncodingDetect.getHtmlEncode(
            bytesOf('<html><head><meta charset="utf-8"></head></html>')),
        'UTF-8',
      );
    });
  });

  group('getEncode —— BOM 优先于统计探测', () {
    test('UTF-16 LE BOM（中文小说常见）', () async {
      final bytes = Uint8List.fromList([
        0xFF, 0xFE, // BOM
        0x9C, 0x55, // 喜
        0x22, 0x6B, // 欢
      ]);
      expect(await EncodingDetect.getEncode(bytes), 'UTF-16LE');
    });

    test('UTF-16 BE / UTF-8 / UTF-32 BOM', () async {
      expect(
        await EncodingDetect.getEncode(
            Uint8List.fromList([0xFE, 0xFF, 0x55, 0x9C])),
        'UTF-16BE',
      );
      expect(
        await EncodingDetect.getEncode(
            Uint8List.fromList([0xEF, 0xBB, 0xBF, 0x61])),
        'UTF-8',
      );
      expect(
        await EncodingDetect.getEncode(
            Uint8List.fromList([0xFF, 0xFE, 0x00, 0x00, 0x61, 0x00])),
        'UTF-32LE',
      );
    });
  });

  group('detectBom —— 同步纠正已持久化的错误 charset', () {
    test('按 BOM 返回编码，无 BOM 返回 null', () {
      expect(
        EncodingDetect.detectBom(Uint8List.fromList([0xFF, 0xFE, 0x41, 0x00])),
        'UTF-16LE',
      );
      expect(
        EncodingDetect.detectBom(Uint8List.fromList([0xFE, 0xFF, 0x00, 0x41])),
        'UTF-16BE',
      );
      // UTF-32LE 前缀与 UTF-16LE 重叠，必须先判 UTF-32
      expect(
        EncodingDetect.detectBom(
          Uint8List.fromList([0xFF, 0xFE, 0x00, 0x00, 0x41]),
        ),
        'UTF-32LE',
      );
      expect(
        EncodingDetect.detectBom(Uint8List.fromList([0x41, 0x42, 0x43])),
        isNull,
      );
      expect(EncodingDetect.detectBom(Uint8List.fromList([])), isNull);
    });

    test('与 getEncode 的 BOM 分支结果一致', () async {
      for (final bytes in [
        Uint8List.fromList([0xEF, 0xBB, 0xBF, 0x61]),
        Uint8List.fromList([0xFF, 0xFE, 0x41, 0x00]),
        Uint8List.fromList([0x00, 0x00, 0xFE, 0xFF, 0x00, 0x41]),
      ]) {
        expect(
          EncodingDetect.detectBom(bytes),
          await EncodingDetect.getEncode(bytes),
        );
      }
    });
  });
}
