// 书源校验卡死回归：校验期间禁止回落主 isolate + 在途任务期间不复位全局开关
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  String read(String p) => File(p).readAsStringSync();

  test('规则求值两处 worker 失败分支都检查禁回落开关', () {
    const path = 'lib/models/analyze_rule/analyze_rule_tool.dart';
    final src = read(path);
    // 两处回落前都要检查 avoidMainIsolateFallback
    const guard = 'WorkerJsEvaluator.avoidMainIsolateFallback';
    expect(src.contains(guard), isTrue);
    // 异步与同步两条路径各有一次守卫（+ 定义处不在此文件）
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
}
