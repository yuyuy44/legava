// 书源校验回归：禁回落主 isolate + 在途任务不复位开关 + 指纹复用
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  String read(String p) => File(p).readAsStringSync();

  test('规则求值两处 worker 失败分支都检查禁回落开关', () {
    final src = read('lib/models/analyze_rule/analyze_rule_tool.dart');
    const guard = 'WorkerJsEvaluator.avoidMainIsolateFallback';
    expect(src.contains(guard), isTrue);
    final occurrences = guard.allMatches(src).length;
    expect(occurrences, greaterThanOrEqualTo(2));
  });

  test('会话收尾在在途任务未退出时不复位全局开关', () {
    final src = read('lib/services/check_source_service.dart');
    final finish = src.substring(
      src.indexOf('void _finishCheckSession()'),
      src.indexOf('/// 停止服务'),
    );
    expect(finish.contains('if (_runningCount == 0)'), isTrue);
    expect(finish.contains('avoidMainIsolateFallback = false'), isTrue);

    final wait = src.substring(src.indexOf('Future<void> _waitForRunningTasks()'));
    expect(wait.contains('avoidMainIsolateFallback = false'), isTrue);
    expect(wait.contains('runtimeTimeoutMs = 60000'), isTrue);
  });

  test('写回路径复用内容指纹，不重复 jsonEncode+MD5', () {
    final src = read('lib/services/check_source_service.dart');
    final start = src.indexOf('static Future<bool> completeCheckAtomically(');
    final end = src.indexOf('/// 更新进度', start);
    final body = src.substring(start, end < 0 ? src.length : end);
    // current 与 source 语义不同，各算一次后复用（原来 3 次）
    final calls = RegExp(r'checkContentOf\(').allMatches(body).length;
    expect(calls, 2, reason: 'current 与 source 各算一次');
    expect(body.contains('currentFingerprint'), isTrue);
    expect(body.contains('sourceFingerprint'), isTrue);
  });
}
