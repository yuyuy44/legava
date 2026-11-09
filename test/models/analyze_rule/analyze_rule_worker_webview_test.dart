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

      test('纯同步规则也整体交给 worker 求值', () async {
        final before = WorkerJsEvaluator.totalEvalCount;
        final rule = AnalyzeRule();
        expect(await rule.evalJSAsync('1 + 41'), '42');
        expect(
          WorkerJsEvaluator.totalEvalCount,
          greaterThan(before),
          reason: '不含异步调用的脚本应走 worker，而不是主 isolate QuickJS',
        );
      }, timeout: const Timeout(Duration(seconds: 60)));

      test('异步脚本（async IIFE）也走 worker 求值', () async {
        final before = WorkerJsEvaluator.totalEvalCount;
        final rule = AnalyzeRule();
        // forceAsync 让脚本走 async IIFE 分支；结果通道应转发回主 isolate
        final result = await rule.evalJSAsync('1 + 41', forceAsync: true);
        expect(result?.toString(), '42');
        expect(
          WorkerJsEvaluator.totalEvalCount,
          greaterThan(before),
          reason: '异步脚本也应交给 worker，而不是主 isolate QuickJS',
        );
      }, timeout: const Timeout(Duration(seconds: 60)));

      test('规则求值走 worker 时仍可用 Packages.java.*（漫画书源回归）', () async {
        // 纯同步规则会走 worker；漏注入 JsPackages.jsSource 时这里会
        // 变成 null / 错误日志，表现为书源整块不可用。
        final rule = AnalyzeRule();
        final result = await rule.evalJSAsync(
          "new Packages.java.lang.String('abc').toString()",
        );
        expect(result?.toString(), 'abc');
      }, timeout: const Timeout(Duration(seconds: 60)));

      test('关闭开关后回落主 isolate 求值', () async {
        WorkerJsEvaluator.enabled = false;
        addTearDown(() => WorkerJsEvaluator.enabled = true);
        final before = WorkerJsEvaluator.totalEvalCount;
        final rule = AnalyzeRule();
        expect(await rule.evalJSAsync('2 + 40'), '42');
        expect(WorkerJsEvaluator.totalEvalCount, before);
      }, timeout: const Timeout(Duration(seconds: 60)));
    },
    skip: engineReady ? false : 'QuickJS 原生库未构建',
  );
}
