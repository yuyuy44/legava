import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/models/analyze_rule/analyze_url.dart';

void main() {
  group('GET 请求 URL 完整性', () {
    test('查询串不被拆成参数：服务端收到的 URL 与源里写的完全一致', () async {
      // 复刻「小宝库·导航」分类的结构：
      // - `?` 出现位置靠前，其后几乎承载整个数据串
      // - 含**两处同名 fm=**（解析成 Map 后必然互相覆盖）
      // - 含不含 `=` 的片段（会被整个丢弃）
      const url =
          'http://127.0.0.1:{PORT}/【https://img/x.jpg?w=260】《幻影导航页》◎影视资源导航◎'
          '★https://m.bidianer.com/【https://g.baidu.com/it/u=1129453011,2142284944&fm=3028&app=3028&f=PNG】《笔点》◎综合网址导航◎'
          '★https://b.com/【http://i.baidu.com/it/u=982342560,1667334085&fm=253】《楚风》◎工具◎';

      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final port = server.port; // close 后不可再读，先取出
      String received = '';
      server.listen((req) {
        received = req.requestedUri.toString();
        final response = req.response
          ..statusCode = HttpStatus.ok
          ..write('ok');
        unawaited(response.close());
      });

      String body;
      try {
        final res = await AnalyzeUrl(
          mUrl: url.replaceFirst('{PORT}', '$port'),
        ).getStrResponseAwait();
        body = res.body ?? '';
      } finally {
        await server.close(force: true);
      }

      expect(body, 'ok', reason: '请求应成功返回内容');

      // 必须**整体一致**。只断言子串会漏过：被覆盖后那些子串往往仍存在，
      // 但 URL 已不是源里写的那个（同名 key 覆盖、顺序打乱、末尾片段移位），
      // 服务端因此拿到完全不同的地址并返回空内容。
      expect(Uri.decodeFull(received), url.replaceFirst('{PORT}', '$port'));
    });

    test('普通查询串仍正常（回归保护）', () async {
      const url = 'http://127.0.0.1:{PORT}/search?q=abc&page=2';

      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final port = server.port;
      String received = '';
      server.listen((req) {
        received = req.requestedUri.toString();
        final response = req.response
          ..statusCode = HttpStatus.ok
          ..write('ok');
        unawaited(response.close());
      });

      String body;
      try {
        final res = await AnalyzeUrl(
          mUrl: url.replaceFirst('{PORT}', '$port'),
        ).getStrResponseAwait();
        body = res.body ?? '';
      } finally {
        await server.close(force: true);
      }

      expect(body, 'ok');
      final decoded = Uri.decodeFull(received);
      expect(decoded, contains('q=abc'));
      expect(decoded, contains('page=2'));
    });

    test('非 2xx 响应保留响应体（对齐原项目 OkHttp）', () async {
      // OkHttpUtils.newCallResponse 重试后仍不成功时 `return response`，
      // 错误页会作为 body 传给规则。Dio 默认对非 2xx 抛异常，
      // 此前返回空 body，使「只用 baseUrl」的源在目标站 5xx 时直接失败。
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final port = server.port;
      server.listen((req) {
        final response = req.response
          ..statusCode = HttpStatus.badGateway
          ..write('<html>502 错误页</html>');
        unawaited(response.close());
      });

      String body;
      int? code;
      try {
        final res = await AnalyzeUrl(
          mUrl: 'http://127.0.0.1:$port/x',
        ).getStrResponseAwait();
        body = res.body ?? '';
        code = res.code;
      } finally {
        await server.close(force: true);
      }

      expect(body, contains('502 错误页'));
      expect(code, HttpStatus.badGateway);
    });
  });
}
