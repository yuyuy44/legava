import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/models/curl_analyze_url_converter.dart';

/// cURL ↔ 书源 URL 规则 - 对应上游 CurlAnalyzeUrlConverter.kt
void main() {
  group('looksLikeCurl', () {
    test('识别带/不带 .exe、前后空白的 curl 命令', () {
      expect(CurlAnalyzeUrlConverter.looksLikeCurl('curl https://a.com'), isTrue);
      expect(
        CurlAnalyzeUrlConverter.looksLikeCurl('  CURL.exe "https://a.com"'),
        isTrue,
      );
      expect(
        CurlAnalyzeUrlConverter.looksLikeCurl('https://a.com,{"method":"POST"}'),
        isFalse,
      );
    });
  });

  group('curlToAnalyzeUrl', () {
    test('纯 GET：只带 followRedirects:false（对齐上游）', () {
      final out = CurlAnalyzeUrlConverter.curlToAnalyzeUrl(
        "curl 'https://a.com/api?x=1'",
      );
      // curl 默认不跟随重定向，上游显式写 false
      expect(out, 'https://a.com/api?x=1,{"followRedirects":false}');
    });

    test('-H 与 -d 生成 method/headers/body', () {
      final out = CurlAnalyzeUrlConverter.curlToAnalyzeUrl(
        "curl 'https://a.com/api' -H 'Content-Type: application/json' "
        "-d '{\"k\":1}'",
      );
      expect(out.startsWith('https://a.com/api,'), isTrue);
      final options = jsonDecode(out.substring(out.indexOf(',') + 1))
          as Map<String, dynamic>;
      expect(options['method'], 'POST');
      expect((options['headers'] as Map)['Content-Type'], 'application/json');
      expect(options['body'], '{"k":1}');
      expect(options['followRedirects'], false);
    });

    test('-X POST 无 body 也带 method', () {
      final out = CurlAnalyzeUrlConverter.curlToAnalyzeUrl(
        "curl -X POST 'https://a.com/api'",
      );
      final options = jsonDecode(out.substring(out.indexOf(',') + 1))
          as Map<String, dynamic>;
      expect(options['method'], 'POST');
    });

    test('多个 -d 用 & 连接（表单）', () {
      final out = CurlAnalyzeUrlConverter.curlToAnalyzeUrl(
        "curl 'https://a.com' -d 'a=1' -d 'b=2'",
      );
      final options = jsonDecode(out.substring(out.indexOf(',') + 1))
          as Map<String, dynamic>;
      expect(options['body'], 'a=1&b=2');
    });

    test('-G 把 body 拼回 query 并用 GET', () {
      final out = CurlAnalyzeUrlConverter.curlToAnalyzeUrl(
        "curl -G 'https://a.com/s' -d 'q=1' -d 'p=2'",
      );
      expect(out, 'https://a.com/s?q=1&p=2,{"followRedirects":false}');
    });

    test('-L 时不写 followRedirects', () {
      final out = CurlAnalyzeUrlConverter.curlToAnalyzeUrl(
        "curl -L 'https://a.com'",
      );
      expect(out, 'https://a.com');
    });

    test('-I / --head 走 HEAD', () {
      final out = CurlAnalyzeUrlConverter.curlToAnalyzeUrl(
        "curl -I 'https://a.com'",
      );
      final options = jsonDecode(out.substring(out.indexOf(',') + 1))
          as Map<String, dynamic>;
      expect(options['method'], 'HEAD');
    });

    test('粘连写法 -XPOST / -H"k: v"', () {
      final out = CurlAnalyzeUrlConverter.curlToAnalyzeUrl(
        'curl -XPOST https://a.com -H\'X-A: 1\'',
      );
      final options = jsonDecode(out.substring(out.indexOf(',') + 1))
          as Map<String, dynamic>;
      expect(options['method'], 'POST');
      expect((options['headers'] as Map)['X-A'], '1');
    });

    test('引号内空格与转义不破坏分词', () {
      final out = CurlAnalyzeUrlConverter.curlToAnalyzeUrl(
        'curl "https://a.com/a b" -H "X-N: v v"',
      );
      expect(out.startsWith('https://a.com/a b,'), isTrue);
    });

    test('空输入 / 非 curl / 缺 URL / 不支持的方法', () {
      expect(
        () => CurlAnalyzeUrlConverter.curlToAnalyzeUrl('  '),
        throwsA(
          isA<CurlConvertException>().having(
            (e) => e.reason,
            'reason',
            CurlConvertErrorReason.emptyInput,
          ),
        ),
      );
      expect(
        () => CurlAnalyzeUrlConverter.curlToAnalyzeUrl('wget https://a.com'),
        throwsA(
          isA<CurlConvertException>().having(
            (e) => e.reason,
            'reason',
            CurlConvertErrorReason.invalidCurl,
          ),
        ),
      );
      expect(
        () => CurlAnalyzeUrlConverter.curlToAnalyzeUrl('curl -H "a: b"'),
        throwsA(
          isA<CurlConvertException>().having(
            (e) => e.reason,
            'reason',
            CurlConvertErrorReason.missingUrl,
          ),
        ),
      );
      expect(
        () => CurlAnalyzeUrlConverter.curlToAnalyzeUrl(
          "curl -X PUT 'https://a.com'",
        ),
        throwsA(
          isA<CurlConvertException>().having(
            (e) => e.reason,
            'reason',
            CurlConvertErrorReason.unsupportedMethod,
          ),
        ),
      );
    });
  });

  group('analyzeUrlToCurl', () {
    test('纯 URL', () {
      expect(
        CurlAnalyzeUrlConverter.analyzeUrlToCurl('https://a.com/x'),
        "curl 'https://a.com/x'",
      );
    });

    test('method/headers/body 还原', () {
      final curl = CurlAnalyzeUrlConverter.analyzeUrlToCurl(
        'https://a.com/api,{"method":"POST","headers":{"X-A":"1"},'
        '"body":"k=v"}',
      );
      expect(curl, contains("-X POST"));
      expect(curl, contains("-H 'X-A: 1'"));
      expect(curl, contains("--data-raw 'k=v'"));
    });

    test('单引号被正确转义', () {
      final curl = CurlAnalyzeUrlConverter.analyzeUrlToCurl(
        "https://a.com,{"
        '"body":"a=\'b\'"}',
      );
      expect(curl, contains(r"a='\''b'\''"));
    });

    test('空输入与非法 JSON 抛错', () {
      expect(
        () => CurlAnalyzeUrlConverter.analyzeUrlToCurl(''),
        throwsA(isA<CurlConvertException>()),
      );
      expect(
        () => CurlAnalyzeUrlConverter.analyzeUrlToCurl('https://a.com,{bad'),
        throwsA(
          isA<CurlConvertException>().having(
            (e) => e.reason,
            'reason',
            CurlConvertErrorReason.invalidAnalyzeUrl,
          ),
        ),
      );
    });
  });

  group('往返', () {
    test('curl → 规则 → curl 保留请求要素', () {
      final rule = CurlAnalyzeUrlConverter.curlToAnalyzeUrl(
        "curl 'https://a.com/api' -H 'X-Token: abc' -d 'q=1'",
      );
      final curl = CurlAnalyzeUrlConverter.analyzeUrlToCurl(rule);
      expect(curl, contains("'https://a.com/api'"));
      expect(curl, contains("-H 'X-Token: abc'"));
      expect(curl, contains("--data-raw 'q=1'"));
      expect(curl, contains('-X POST'));
    });
  });
}
