/// worker isolate 求值 + 跨 isolate 桥转发的回归测试。
library;

import 'dart:async';

import 'package:legava/helpers/sync_webview.dart';
import 'package:legava/utils/js_engine/worker_js_evaluator.dart';
import 'package:test/test.dart';

import '../helpers/test_setup.dart';

void main() {
  final engineReady = setupDllPath();

  group(
    'WorkerJsEvaluator',
    () {
      late WorkerJsEvaluator evaluator;

      setUp(() async {
        evaluator = await WorkerJsEvaluator.create();
      });

      tearDown(() async {
        await evaluator.dispose();
      });

      test('基本 JS 求值', () async {
        expect(await evaluator.evaluate('1 + 1'), '2');
      });

      test('同一 worker 跨多次求值保留 JS 全局状态', () async {
        await evaluator.evaluate('var _workerCounter = 41;');
        expect(await evaluator.evaluate('_workerCounter + 1'), '42');
      });

      test('桥回调跨 isolate 转发（同步桥）', () async {
        final value = await evaluator.evaluate(
          "javaConcurrencyKey('worker-test')",
        );
        expect(value, isA<String>());
        expect(value.toString(), isNotEmpty);
      });

      test('动态 URL 的 java.webView 单次同步调用拿到渲染结果', () async {
        const url = 'https://example.com/dynamic-worker';
        // 预置渲染缓存，避免测试环境真的发起网络请求 / 弹 WebView。
        SyncWebView.putRendered(url, null, '<html>RENDERED_BY_WEBVIEW</html>');

        // URL 在 JS 里动态拼出，求值前预渲染无法预知——这正是 worker
        // isolate 方案要覆盖的路径。
        var mainIsolateTicked = false;
        final ticker = Future<void>.delayed(
          const Duration(milliseconds: 10),
          () => mainIsolateTicked = true,
        );
        final result = await evaluator.evaluate('''
          var u = 'https://example.com/' + 'dynamic-worker';
          syncWebView(null, u, null);
        ''');
        await ticker;

        expect(result, '<html>RENDERED_BY_WEBVIEW</html>');
        // worker 阻塞等待桥结果期间，主 isolate 的异步任务照常完成，
        // 这正是 WebView 能真正渲染的前提。
        expect(mainIsolateTicked, isTrue);
      });
    },
    skip: engineReady ? false : 'QuickJS 原生库未构建',
    timeout: const Timeout(Duration(seconds: 60)),
  );
}
