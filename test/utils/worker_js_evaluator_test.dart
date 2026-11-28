/// worker isolate 求值 + 跨 isolate 桥转发的回归测试。
library;

import 'dart:async';
import 'dart:convert';

import 'package:legava/helpers/sync_webview.dart';
import 'package:legava/models/analyze_rule/java_bindings.dart';
import 'package:legava/utils/js_engine/js_engine_manager.dart';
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

      test('异步 Future 桥回调跨 isolate 转发，主 isolate 保持自由', () async {
        var mainIsolateTicked = false;
        final ticker = Future<void>.delayed(
          const Duration(milliseconds: 20),
          () => mainIsolateTicked = true,
        );
        // 覆盖一个原本返回 Future 的桥（ajax），验证主 isolate 会 await
        // 它、worker 会同步阻塞等到结果，而不是拿到 [object Promise]。
        final result = await evaluator.evaluate(
          'ajax("probe")',
          bridgeOverrides: <String, Function>{
            'ajax': (dynamic args) async {
              await Future<void>.delayed(const Duration(milliseconds: 60));
              return 'ASYNC_BRIDGE_OK';
            },
          },
        );
        await ticker;
        expect(result, 'ASYNC_BRIDGE_OK');
        // 桥回调的 60ms 等待期间主 isolate 事件循环没有被冻住
        expect(mainIsolateTicked, isTrue);
      });

      test('worker 引擎提供 Packages.java.* 兼容层（书源 jsLib 回归）', () async {
        // 主 isolate 由 _ensureJsEngine() 注入 JsPackages.jsSource；worker
        // 引擎漏注入时，用 MessageDigest / org.jsoup.Jsoup 的漫画书源会报
        // ReferenceError: 'Packages' is not defined。
        final result = await evaluator.evaluate(
          'JSON.stringify({'
          "defined: typeof Packages !== 'undefined',"
          'str: typeof Packages.java.lang.String,'
          'jsoup: typeof Packages.org.jsoup.Jsoup,'
          "bytes: new Packages.java.lang.String('abc').getBytes()"
          '})',
        );
        final decoded = jsonDecode(result as String) as Map;
        expect(decoded['defined'], true);
        expect(decoded['str'], isNot('undefined'));
        expect(decoded['jsoup'], isNot('undefined'));
        // getBytes 走 pkgStringToBytes 桥，顺带验证兼容层桥也跨 isolate 可用
        expect(decoded['bytes'], [97, 98, 99]);
      });

      test('worker 里 java.ajax 走异步桥，同步 HTTP 不再阻塞主 isolate', () async {
        // 番茄系 jsLib 的 jv.ajax(...) 在 worker 求值下若走同步 Rust HTTP，
        // 桥回调会阻塞主 isolate，表现为发现页内容加载转圈。
        final result = await evaluator.evaluate(
          '$kJavaObjectScript\n'
          'JSON.parse(java.ajax("https://x.test/api")).data;',
          bridgeOverrides: <String, Function>{
            // 触发了同步通道就会拿到这个哨兵，JSON.parse 随即失败
            'pkgSyncAjax': (dynamic args) => 'SYNC_SHOULD_NOT_RUN',
            'ajax': (dynamic args) => '{"data":42}',
          },
        );
        expect(result, '42');
      });

      test('主 isolate 同步求值下 java.ajax 空响应仍回落异步桥', () async {
        // worker 里已跳过同步通道，但主 isolate 同步求值仍依赖它；
        // 空响应必须继续回落，否则 JSON.parse('') 又会出现。
        final manager = JsEngineManager.createSync();
        final engine = manager.createEngine('ajax_fallback');
        engine.evaluate(
          'var pkgSyncAjax = function(){ return ""; };'
          'var __ajaxCalls = 0;'
          'var ajax = function(){ __ajaxCalls++; return "OK"; };',
        );
        engine.evaluate(kJavaObjectScript);
        final r = engine.evaluate(
          'java.ajax("https://x.test") + "|" + __ajaxCalls;',
        );
        expect(r.stringResult, 'OK|1');
        await manager.dispose();
      });

      test('worker 引擎注入 JS 全局能力补齐（Intl / structuredClone）', () async {
        // JsEngineManager.createEngine() 会给每个主 isolate 引擎注入
        // kJsPolyfillSource，worker 引擎同样不能漏，否则用 Intl 的规则会
        // 接着报 xxx is not defined。
        final result = await evaluator.evaluate(
          'JSON.stringify({intl: typeof Intl, clone: typeof structuredClone})',
        );
        final decoded = jsonDecode(result as String) as Map;
        expect(decoded['intl'], isNot('undefined'));
        expect(decoded['clone'], 'function');
      });

      test('作用域超过上限时淘汰最旧 runtime 并重置其状态', () async {
        const keys = <String>[
          'lru-scope-1',
          'lru-scope-2',
          'lru-scope-3',
          'lru-scope-4',
          'lru-scope-5',
          'lru-scope-6',
          'lru-scope-7',
          'lru-scope-8',
          'lru-scope-9',
        ];
        for (final key in keys) {
          await evaluator.evaluate(
            'var _lruMark = "$key"; _lruMark;',
            scopeKey: key,
            prelude: 'var _preludeMarker = 1;',
          );
        }
        // 第 1 个 scope 已被淘汰：它自己的全局状态不再存在。
        final evicted = await evaluator.evaluate(
          'typeof _lruMark + "|" + typeof _preludeMarker',
          scopeKey: keys.first,
          prelude: 'var _preludeMarker = 1;',
        );
        expect(evicted, 'undefined|number', reason: 'prelude 应在淘汰后重新注入');
      });

      test('求值进行中销毁 worker 会延迟到求值结束（避免原生 UAF）', () async {
        final worker = await WorkerJsEvaluator.create();
        final future = worker.evaluate(
          'ajax("slow")',
          bridgeOverrides: <String, Function>{
            'ajax': (dynamic args) async {
              await Future<void>.delayed(const Duration(milliseconds: 80));
              return 'DONE';
            },
          },
        );
        await Future<void>.delayed(const Duration(milliseconds: 10));
        // 若此时杀掉 isolate / 释放共享槽，求值会超时或触发原生崩溃
        await worker.dispose();
        expect(await future, 'DONE');
      });

      test('不同作用域共用一个 isolate，但各自保留独立全局状态', () async {
        const keyA = 'shared-isolate-scope-a';
        const keyB = 'shared-isolate-scope-b';
        final a = await WorkerJsEvaluator.forScope(keyA);
        final b = await WorkerJsEvaluator.forScope(keyB);
        expect(identical(a, b), isTrue, reason: '切源不应重新 spawn isolate');

        await a.evaluate('var _scopeMark = "A";', scopeKey: keyA);
        expect(await a.evaluate('_scopeMark', scopeKey: keyA), 'A');
        expect(await b.evaluate('typeof _scopeMark', scopeKey: keyB), 'undefined');
      });

      test('启动预热可重复调用，后续作用域复用同一个 isolate', () async {
        WorkerJsEvaluator.prewarm();
        WorkerJsEvaluator.prewarm();
        const scope = 'after-startup-prewarm';
        final worker = await WorkerJsEvaluator.forScope(scope);
        expect(await worker.evaluate('1 + 1', scopeKey: scope), '2');
      });

      test('postScript 在同一 worker 求值后回传附加结果（infoMap 持久化）', () async {
        final result = await evaluator.evaluateDetailed(
          'var infoMap = {a: 1}; infoMap.b = 2; "OK";',
          postScript: 'JSON.stringify(infoMap)',
        );
        expect(result.value, 'OK');
        expect(jsonDecode(result.postValue as String), {'a': 1, 'b': 2});
      });
    },
    skip: engineReady ? false : 'QuickJS 原生库未构建',
    timeout: const Timeout(Duration(seconds: 60)),
  );
}
