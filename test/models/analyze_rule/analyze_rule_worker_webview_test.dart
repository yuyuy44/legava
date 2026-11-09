/// 接入级验证：动态 URL 的 `java.webView` 走 worker isolate 求值，
/// 单次同步调用拿到渲染后 HTML。
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/sync_webview.dart';
import 'package:legava/models/analyze_rule/analyze_rule_tool.dart';
import 'package:legava/utils/js_engine/worker_js_evaluator.dart';

import '../../helpers/test_setup.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final engineReady = setupDllPath();

  group(
    'AnalyzeRule 动态 URL WebView → worker',
    () {
      test('evalJSAsync 单次同步调用拿到渲染后 HTML', () async {
        const url = 'https://example.com/dynamic-rule';
        // 预置渲染缓存，避免测试环境真的弹 WebView / 发起网络请求。
        SyncWebView.putRendered(url, null, '<html>RENDERED_BY_RULE</html>');

        final rule = AnalyzeRule();
        final result = await rule.evalJSAsync('''
          var u = 'https://example.com/' + 'dynamic-rule';
          var html = java.webView(null, u, null);
          String(html);
        ''');

        expect(result, isNotNull, reason: 'worker 求值不应失败回落成 null');
        expect(result.toString(), contains('RENDERED_BY_RULE'));
        // 确认确实创建了 worker 作用域，而不是走回主 isolate 的预渲染兜底
        expect(WorkerJsEvaluator.activeScopeCount, greaterThan(0));
      }, timeout: const Timeout(Duration(seconds: 60)));
    },
    skip: engineReady ? false : 'QuickJS 原生库未构建',
  );
}
