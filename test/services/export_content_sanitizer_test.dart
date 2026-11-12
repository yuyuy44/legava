import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/services/export_content_sanitizer.dart';

/// 导出内容净化 - 对应上游 ExportContentSanitizer.kt
void main() {
  String img(String src) => '<img src="$src">';

  group('isExportReviewImage', () {
    test('getDP/getZP 点击脚本判定为段评图标', () {
      expect(
        isExportReviewImage('https://a.com/x.png,{"click":"getDP(1, 2)"}'),
        isTrue,
      );
      expect(
        isExportReviewImage('https://a.com/x.png,{"click":"getZP(3)"}'),
        isTrue,
      );
    });

    test('dpshow + dpurl 判定为段评图标', () {
      expect(
        isExportReviewImage(
          'https://a.com/x.png,{"click":"dpshow(1)","js":"dpurl(1)"}',
        ),
        isTrue,
      );
    });

    test('style=text + reviewCount>0 + 有 click 判定为段评图标', () {
      expect(
        isExportReviewImage(
          'https://a.com/x.png,{"style":"text","reviewCount":"12","click":"x()"}',
        ),
        isTrue,
      );
    });

    test('普通图片、无选项、非法 JSON 都不是段评图标', () {
      expect(isExportReviewImage('https://a.com/cover.jpg'), isFalse);
      expect(isExportReviewImage(''), isFalse);
      expect(isExportReviewImage(null), isFalse);
      expect(
        isExportReviewImage('https://a.com/x.png,{bad json'),
        isFalse,
      );
      // reviewCount 为 0
      expect(
        isExportReviewImage(
          'https://a.com/x.png,{"style":"text","reviewCount":"0","click":"x()"}',
        ),
        isFalse,
      );
      // 有 click 但 style 不是 text
      expect(
        isExportReviewImage(
          'https://a.com/x.png,{"style":"icon","reviewCount":"5","click":"x()"}',
        ),
        isFalse,
      );
    });
  });

  group('sanitizeExportContent', () {
    test('剔除段评图标，保留普通插图', () {
      final content =
          '文字${img('https://a.com/cover.jpg')}'
          '更多${img('https://a.com/r.png,{"click":"getDP(1,2)"}')}结尾';
      final out = sanitizeExportContent(content);
      expect(out.contains('cover.jpg'), isTrue);
      expect(out.contains('r.png'), isFalse);
      expect(out.contains('文字'), isTrue);
      expect(out.contains('结尾'), isTrue);
    });

    test('清掉零宽空格与 BOM', () {
      final out = sanitizeExportContent('a\u200Bb\uFEFFc');
      expect(out, 'abc');
    });

    test('无图片时只清不可见字符（保持原文其它部分不变）', () {
      const content = '纯文本\u200B内容';
      expect(sanitizeExportContent(content), '纯文本内容');
    });
  });

  group('removeExportImages', () {
    test('去掉全部图片标签', () {
      final content =
          '前${img('https://a.com/1.jpg')}中${img('https://a.com/2.jpg')}后';
      expect(removeExportImages(content), '前中后');
    });

    test('无图片时原样返回', () {
      expect(removeExportImages('无图'), '无图');
    });
  });

  test('导出服务已接入净化（并行与串行分支）', () {
    final source = File(
      'lib/services/export_book_service.dart',
    ).readAsStringSync();
    expect(source.contains('sanitizeExportContent('), isTrue);
    expect(source.contains('removeExportImages('), isTrue);
    // 段评图标不写成图片文件
    expect(source.contains('if (isExportReviewImage(src)) continue;'), isTrue);
  });
}
