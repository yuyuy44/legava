/// 桥接成本基准（阶段 0 测量工具）
///
/// 迁移方案见 `docs/engine-migration.md`：**先测再决定**要不要把引擎搬到 Rust。
/// 这组用例不校验业务逻辑，只把关键数字打出来，供判断投入产出：
///
/// ```bash
/// flutter test test/perf/js_bridge_bench_test.dart
/// ```
///
/// 关注三个数：
/// 1. `evaluate` 单次成本 —— 引擎调用的地板价
/// 2. 同步桥单次往返 —— 每次 `java.xxx` 的固定开销
/// 3. 两者差值 —— 桥接协议（JSON + 忙等）自身的成本
///
/// 判断标准：一次正文解析的宿主调用次数 × 往返成本，若占总耗时 < 5%，
/// 则「搬引擎」的收益不足以支撑 6–10 周的重写。
library;

import 'dart:io' show stdout;

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_qjs_next/flutter_qjs.dart';

void main() {
  test('JS 引擎与同步桥的单次成本', () {
    final rt = getJavascriptRuntime(xhr: false);

    // ---------- 1) 纯求值 ----------
    const n1 = 2000;
    for (var i = 0; i < 50; i++) {
      rt.evaluate('1+1'); // 预热
    }
    var sw = Stopwatch()..start();
    for (var i = 0; i < n1; i++) {
      rt.evaluate('1+1');
    }
    final evalUs = sw.elapsedMicroseconds / n1;

    // ---------- 2) 同步桥往返（复刻 js_bridge 的轮询协议） ----------
    rt.onMessage('bench', (args) {
      final r = (args is List && args.isNotEmpty) ? args[0] : args;
      rt.evaluate('_bridgeResult_bench = ${r == null ? 'null' : '"$r"'};');
    });
    rt.evaluate('''
      var bench = function(v) {
        _bridgeResult_bench = undefined;
        sendMessage('bench', JSON.stringify([v]));
        var t = Date.now();
        while (_bridgeResult_bench === undefined) {
          if (Date.now() - t > 500) return null;
        }
        return _bridgeResult_bench;
      };
    ''');

    for (var i = 0; i < 50; i++) {
      rt.evaluate('bench($i)'); // 预热
    }
    const n2 = 500;
    sw = Stopwatch()..start();
    for (var i = 0; i < n2; i++) {
      rt.evaluate('bench($i)');
    }
    final bridgeUs = sw.elapsedMicroseconds / n2;

    // ---------- 3) 同次数纯 JS 调用（不跨语言） ----------
    rt.evaluate('var local = function(v){ return v + 1; };');
    sw = Stopwatch()..start();
    for (var i = 0; i < n2; i++) {
      rt.evaluate('local($i)');
    }
    final localUs = sw.elapsedMicroseconds / n2;
    stdout.writeln('''
┌─ 桥接成本基准 ────────────────────────────
│ evaluate 简单表达式 : ${evalUs.toStringAsFixed(1)} µs/次
│ 同步桥往返         : ${bridgeUs.toStringAsFixed(1)} µs/次
│ 纯 JS 函数调用     : ${localUs.toStringAsFixed(1)} µs/次
│ 桥接协议净开销     : ${(bridgeUs - evalUs).toStringAsFixed(1)} µs/次
└──────────────────────────────────────────
参考：一次正文解析的宿主调用通常在 20–200 次之间。
    200 次 × 上表净开销 = 桥接总成本，与整章耗时（通常 0.5–3s）对比即可判断。
''');

    // 只做粗粒度断言，避免不同机器上抖动导致失败
    expect(bridgeUs, greaterThan(0));
  });
}
