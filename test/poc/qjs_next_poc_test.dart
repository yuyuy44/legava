// flutter_qjs_next 能力验证（POC，验证通过后再决定是否替换引擎）
//
// 三个必须成立的点：
// 1. timeout 能中断死循环（否则书源死循环会冻结整个应用）
// 2. 超时后引擎仍可复用（否则每个卡住的源都要重建引擎）
// 3. 同步桥接可用（书源的 java.ajax 等是同步写法，必须保持）

import 'package:flutter_qjs_next/flutter_qjs.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_setup.dart';

void main() {
  // 没构建过插件（或非 Windows 且库缺失）时跳过，而不是让整条测试报红：
  // 这不是功能回归，只是当前环境没有 native 库。
  // 构建方式：flutter build windows --debug
  if (!setupDllPath()) {
    test('POC 需要 flutter_qjs_next 原生库', () {
      // 占位，实际不会执行（skip）
    }, skip: '未找到 flutter_qjs_next_plugin.dll，先执行 flutter build windows --debug');
    return;
  }

  test('POC-1: timeout 能中断死循环', () {
    final runtime = getJavascriptRuntime(timeout: 1500);
    final sw = Stopwatch()..start();
    final result = runtime.evaluate('while(true){}');
    sw.stop();
    // ignore: avoid_print
    print(
      '[POC-1] elapsed=${sw.elapsedMilliseconds}ms '
      'isError=${result.isError} msg=${result.stringResult}',
    );

    expect(result.isError, isTrue, reason: '死循环应当被中断并返回错误');
    // 必须远小于「永久阻塞」，留足余量
    expect(sw.elapsedMilliseconds, lessThan(15000));

    runtime.dispose();
  });

  test('POC-2: 超时后同一个引擎仍可执行', () {
    final runtime = getJavascriptRuntime(timeout: 1000);

    final interrupted = runtime.evaluate('while(true){}');
    expect(interrupted.isError, isTrue);

    final after = runtime.evaluate('1 + 1');
    // ignore: avoid_print
    print(
      '[POC-2] afterTimeout isError=${after.isError} '
      'value=${after.stringResult}',
    );
    expect(after.isError, isFalse, reason: '超时不应让引擎进入不可用状态');
    expect(after.stringResult.trim(), '2');

    runtime.dispose();
  });

  test('POC-3: 同步桥接往返', () {
    final runtime = getJavascriptRuntime();
    final received = <String>[];
    runtime.setupBridge('echo', (args) {
      received.add(args.toString());
    });

    final r = runtime.evaluate("sendMessage('echo', 'hello-qjs')");
    // ignore: avoid_print
    print('[POC-3] send isError=${r.isError} received=$received');

    expect(r.isError, isFalse);
    expect(received.join(','), contains('hello-qjs'));

    runtime.dispose();
  });

  test('POC-4: 超时对正常脚本不误伤', () {
    final runtime = getJavascriptRuntime(timeout: 3000);
    final r = runtime.evaluate('''
      var s = 0;
      for (var i = 0; i < 200000; i++) { s += i; }
      String(s);
    ''');
    // ignore: avoid_print
    print('[POC-4] isError=${r.isError} value=${r.stringResult}');

    expect(r.isError, isFalse, reason: '正常脚本不应被 3s 超时误杀');
    runtime.dispose();
  });
}
