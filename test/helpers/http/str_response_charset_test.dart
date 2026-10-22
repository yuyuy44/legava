import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/http/str_response.dart';
import 'package:legava/utils/app_charset.dart';
import 'package:legava/utils/encoding_detect.dart';

/// GBK/GB2312 站点的正文解码
///
/// 对应上游 `OkHttpUtils.ResponseBody.text()`：
/// 响应头 charset → HTML `<meta>` 声明 → UTF-8。
/// 典型场景 `m.jpxs123.top`：响应头不带 charset，页面里写
/// `<meta http-equiv="Content-Type" content="text/html; charset=gb2312">`。
void main() {
  Uint8List gbkBytes(String text) {
    final encoding = AppCharset.getByName('gbk')!;
    return Uint8List.fromList(encoding.encode(text));
  }

  Response dioResponse(Uint8List bytes, {String? contentType}) {
    return Response(
      requestOptions: RequestOptions(path: '/'),
      data: bytes,
      statusCode: 200,
      headers: Headers.fromMap({
        if (contentType != null) 'content-type': [contentType],
      }),
    );
  }

  const gbPage =
      '<html><head>'
      '<meta http-equiv="Content-Type" content="text/html; charset=gb2312" />'
      '<title>精品小说|校园小说</title>'
      '</head><body>穿越后我成了女帝的前夫</body></html>';

  test('EncodingDetect 能从 http-equiv content 里读出 gb2312', () {
    expect(EncodingDetect.getHtmlEncodeSync(gbkBytes(gbPage)), 'gb2312');
  });

  test('EncodingDetect 支持 <meta charset> 与 BOM', () {
    expect(
      EncodingDetect.getHtmlEncodeSync(
        gbkBytes('<html><head><meta charset="gbk"></head></html>'),
      ),
      'gbk',
    );
    expect(
      EncodingDetect.getHtmlEncodeSync(
        Uint8List.fromList([0xEF, 0xBB, 0xBF, 0x3C, 0x68]),
      ),
      'UTF-8',
    );
    expect(
      EncodingDetect.getHtmlEncodeSync(gbkBytes('<html></html>')),
      isNull,
    );
  });

  test('响应头没有 charset 时按页面 meta 解码（不再乱码）', () {
    final response = StrResponse.fromDioResponse(
      dioResponse(gbkBytes(gbPage), contentType: 'text/html'),
    );
    expect(response.body, contains('精品小说'));
    expect(response.body, contains('穿越后我成了女帝的前夫'));
  });

  test('响应头声明了 charset 时以响应头为准', () {
    final response = StrResponse.fromDioResponse(
      // 页面 meta 写 gbk，但响应头声明 utf-8 → 按 utf-8 解码
      dioResponse(
        Uint8List.fromList(
          utf8.encode('<html><head><meta charset="gbk"></head>中文</html>'),
        ),
        contentType: 'text/html; charset=utf-8',
      ),
    );
    expect(response.body, contains('中文'));
  });

  test('UTF-8 BOM 不会被留在正文开头', () {
    final response = StrResponse.fromDioResponse(
      dioResponse(
        Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode('<html>ok</html>')]),
        contentType: 'text/html',
      ),
    );
    expect(response.body, '<html>ok</html>');
  });
}
