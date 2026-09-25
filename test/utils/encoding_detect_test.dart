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
/// **没有覆盖 `hasBom` / `removeUtf8Bom` / `addUtf8Bom`**：这三个（及其 5 个
/// BOM 常量）在原项目 `EncodingDetect.kt`（97 行）里并不存在，是移植时加的，
/// 且全库**零调用点**——按「先查调用点再决定测不测」，不为零调用的代码建测试。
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
}
