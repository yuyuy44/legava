import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/models/analyze_rule/analyze_url.dart';

import '../../helpers/test_setup.dart';

/// HEAD 请求与 callTime 测试
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    setupDllPath();
  });

  test('URL option HEAD 走 HEAD 请求并记录 callTime', () async {
    // TestWidgetsFlutterBinding 默认把 HttpClient 替换成 400 桩，
    // 这里恢复真实 HttpClient 才能访问本地服务器。
    HttpOverrides.global = null;

    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) {
      request.response.headers.set('x-test-head', 'yes');
      request.response.statusCode = 200;
      unawaited(request.response.close());
    });

    try {
      final analyzer = AnalyzeUrl(
        mUrl: 'http://127.0.0.1:${server.port}/api,{"method":"HEAD"}',
      );

      expect(analyzer.method, 'HEAD');

      final response = await analyzer.getStrResponseAwait();
      expect(response.code, 200);
      expect(response.headers['x-test-head'], 'yes');
      expect(response.callTime, greaterThanOrEqualTo(0));
    } finally {
      await server.close(force: true);
    }
  });
}
