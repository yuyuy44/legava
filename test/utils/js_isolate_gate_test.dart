/// 可行性验证：QuickJS 引擎在 worker isolate 中创建，JS 的**同步**桥调用
/// 通过共享原生内存阻塞等待主 isolate 的**异步**结果。
///
/// 这是 `java.webView` 严格等价的基础：上游 Rhino 用 `runBlocking` 阻塞 JS
/// 线程、UI 线程渲染 WebView；本端对应为 worker isolate 阻塞 JS 线程、
/// 主 isolate（WebView 所在）保持事件循环自由。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';

import 'package:ffi/ffi.dart';
import 'package:flutter_qjs_next/flutter_qjs.dart';
import 'package:test/test.dart';

import '../helpers/test_setup.dart';

/// worker 入口：必须是顶层 / 静态函数才能传给 Isolate.spawn。
void _workerEntry(Map<dynamic, dynamic> init) {
  final SendPort reply = init[#port] as SendPort;
  final SendPort requests = init[#requests] as SendPort;
  final Pointer<IntPtr> slot = Pointer<IntPtr>.fromAddress(init[#slot] as int);

  try {
    final runtime = getJavascriptRuntime();

    // 模拟 JsBridge._register 的同步桥：Dart 回调在 JS 求值期间被 FFI 同步
    // 调用，这里阻塞等待主 isolate 把结果写进共享内存，再 evaluate 回写
    // JS 全局变量。JS 侧看到的仍是一次同步调用。
    runtime.onMessage('hostAsync', (dynamic args) {
      final list = args is List ? args : <dynamic>[args];
      requests.send({'v': list.isNotEmpty ? list[0] : null});
      slot.value = 0;
      var waited = 0;
      while (slot.value == 0 && waited < 5000) {
        sleep(const Duration(milliseconds: 1));
        waited++;
      }
      final addr = slot.value;
      final String value;
      if (addr == 0 || addr == -1) {
        value = 'TIMEOUT';
      } else {
        final ptr = Pointer<Utf8>.fromAddress(addr);
        value = ptr.toDartString();
        malloc.free(ptr);
      }
      runtime.evaluate('_bridgeResult_hostAsync = ${jsonEncode(value)};');
    });

    runtime.evaluate('''
      var _bridgeResult_hostAsync;
      var hostAsync = function(v) {
        _bridgeResult_hostAsync = undefined;
        sendMessage('hostAsync', JSON.stringify([v]));
        var t = Date.now();
        while (_bridgeResult_hostAsync === undefined) {
          if (Date.now() - t > 6000) return 'JS_TIMEOUT';
        }
        return _bridgeResult_hostAsync;
      };
    ''');

    final result = runtime.evaluate("hostAsync('abc')");
    reply.send({'value': result.rawResult, 'isError': result.isError});
    runtime.dispose();
  } catch (e) {
    reply.send({'error': e.toString()});
  }
}

void main() {
  final engineReady = setupDllPath();

  group('worker isolate JS 求值 + 跨 isolate 同步门', () {
    test('JS 同步调用能等到主 isolate 的异步结果', () async {
      if (!engineReady) {
        markTestSkipped('QuickJS 原生库未构建');
        return;
      }

      final slot = calloc<IntPtr>();
      slot.value = 0;
      final requestPort = ReceivePort();
      final replyPort = ReceivePort();

      // 主 isolate 侧：模拟 WebView 渲染——先 await 一段异步工作，再把结果
      // 写进共享内存。若主 isolate 事件循环被冻住，这里永远不会完成。
      var mainIsolateTicked = false;
      requestPort.listen((dynamic msg) async {
        await Future<void>.delayed(const Duration(milliseconds: 80));
        final value = 'rendered:${(msg as Map)['v']}';
        final ptr = value.toNativeUtf8();
        slot.value = ptr.address;
      });
      final ticker = Future<void>.delayed(
        const Duration(milliseconds: 20),
        () => mainIsolateTicked = true,
      );

      await Isolate.spawn(_workerEntry, <dynamic, dynamic>{
        #port: replyPort.sendPort,
        #requests: requestPort.sendPort,
        #slot: slot.address,
      });

      final reply = await replyPort.first.timeout(
        const Duration(seconds: 15),
      ) as Map;
      await ticker;

      expect(reply[#error] ?? reply['error'], isNull, reason: '$reply');
      expect(reply['isError'], isFalse, reason: '$reply');
      expect(reply['value'], 'rendered:abc');
      // 关键断言：worker 阻塞期间主 isolate 的异步任务照常完成
      expect(mainIsolateTicked, isTrue);

      requestPort.close();
      replyPort.close();
      calloc.free(slot);
    }, timeout: const Timeout(Duration(seconds: 25)));
  });
}
