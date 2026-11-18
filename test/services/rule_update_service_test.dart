import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/rule_sub.dart';

/// 规则订阅自动更新（审查报告维度6.2）
/// 上游 MainViewModel.ruleSubsUp + RuleUpdate.cacheSource：
/// 启动后检查 autoUpdate 的订阅，未到间隔跳过，有更新则打开导入界面或静默入库。
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('规则订阅实体具备上游 5 个字段与 copyWith 传递', () {
    final sub = RuleSub(
      updateInterval: 24,
      silentUpdate: true,
      js: 'code',
      showRule: 'rule',
      sourceUrl: 'https://x',
    );
    expect(sub.updateInterval, 24);
    expect(sub.silentUpdate, isTrue);
    expect(sub.js, 'code');
    expect(sub.showRule, 'rule');
    expect(sub.sourceUrl, 'https://x');

    final copied = sub.copyWith(updateInterval: 48, silentUpdate: false);
    expect(copied.updateInterval, 48);
    expect(copied.silentUpdate, isFalse);
    expect(copied.js, 'code');
  });

  test('cacheSource 按 update + updateInterval 小时判定跳过', () {
    final source = read('lib/services/rule_update_service.dart');
    final start = source.indexOf('Future<RuleUpdateResult> cacheSource(');
    final body = source.substring(start, start + 700);
    expect(
      body.contains('ruleSub.update + ruleSub.updateInterval * 3600 * 1000'),
      isTrue,
    );
    expect(body.contains('RuleUpdateResult.skipped'), isTrue);
  });

  test('三类订阅分别处理：书源/订阅源/替换规则', () {
    final source = read('lib/services/rule_update_service.dart');
    expect(source.contains('case 0: // 书源'), isTrue);
    expect(source.contains('case 1: // 订阅源'), isTrue);
    expect(source.contains('case 2: // 替换规则'), isTrue);
    expect(source.contains('sub.silentUpdate'), isTrue);
    expect(source.contains('_openImport(sub)'), isTrue);
  });

  test('启动时 1 秒后调度，事件在 App 根节点打开在线导入页', () {
    final main = read('lib/main.dart');
    expect(main.contains('RuleUpdateService.ruleSubsUp(appDb)'), isTrue);
    expect(main.contains('Duration(seconds: 1)'), isTrue);

    final app = read('lib/legava_app.dart');
    expect(app.contains('EventBus.ruleSubImport'), isTrue);
    expect(app.contains("'/onLineImport?url="), isTrue);

    final router = read('lib/ui/app_router.dart');
    expect(router.contains("path: '/onLineImport'"), isTrue);
  });
}
