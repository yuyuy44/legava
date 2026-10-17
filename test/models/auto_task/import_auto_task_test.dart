import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/auto_task_rule.dart';
import 'package:legava/models/auto_task/auto_task.dart';
import 'package:legava/ui/auto_task/import_auto_task_view_model.dart';

/// 定时任务导入测试（对应上游 ImportAutoTaskViewModel/AutoTask 导入行为）
void main() {
  AutoTaskRule rule({
    String id = 'x',
    String name = '任务',
    String? cron = '*/30 * * * *',
    String script = '({"type":"refreshToc","bookUrl":"u"})',
    int customOrder = 0,
    int lastRunAt = 0,
    String? lastResult,
  }) {
    return AutoTaskRule(
      id: id,
      name: name,
      cron: cron,
      script: script,
      customOrder: customOrder,
      lastRunAt: lastRunAt,
      lastResult: lastResult,
    );
  }

  group('ImportAutoTaskViewModel.validateImportedTask', () {
    test('合法任务原样通过（trim 后）', () {
      final validated = ImportAutoTaskViewModel.validateImportedTask(
        rule(name: '  任务  '),
      );
      expect(validated.name, '任务');
      expect(validated.cron, '*/30 * * * *');
    });

    test('cron 为空时回退默认值', () {
      final validated = ImportAutoTaskViewModel.validateImportedTask(
        rule(cron: null),
      );
      expect(validated.cron, AutoTask.defaultCron);
    });

    test('名称为空抛错', () {
      expect(
        () => ImportAutoTaskViewModel.validateImportedTask(rule(name: '  ')),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('auto_task_name_required'),
          ),
        ),
      );
    });

    test('cron 非法抛错', () {
      expect(
        () => ImportAutoTaskViewModel.validateImportedTask(rule(cron: 'bad')),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('auto_task_cron_invalid'),
          ),
        ),
      );
    });

    test('脚本为空抛错', () {
      expect(
        () => ImportAutoTaskViewModel.validateImportedTask(rule(script: '  ')),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('auto_task_script_empty'),
          ),
        ),
      );
    });

    test('@js: 包装的脚本视为非空', () {
      final validated = ImportAutoTaskViewModel.validateImportedTask(
        rule(script: '@js:1+1'),
      );
      expect(AutoTask.normalizeScript(validated.script), '1+1');
    });
  });

  group('ImportAutoTaskViewModel.isSameForImport', () {
    test('配置一致判定为相同', () {
      final a = rule();
      final b = rule(customOrder: 5, lastRunAt: 100, lastResult: 'ok');
      expect(ImportAutoTaskViewModel.isSameForImport(a, b), true);
    });

    test('cron 不同判定为不同', () {
      expect(
        ImportAutoTaskViewModel.isSameForImport(rule(), rule(cron: '0 4 * * *')),
        false,
      );
    });

    test('脚本不同判定为不同', () {
      expect(
        ImportAutoTaskViewModel.isSameForImport(
          rule(),
          rule(script: '({"type":"notify"})'),
        ),
        false,
      );
    });
  });

  group('AutoTask.prepareImportedAutoTasks', () {
    test('新任务按 maxOrder 递增追加', () {
      final local = [rule(id: 'a', customOrder: 0), rule(id: 'b', customOrder: 3)];
      final imported = [rule(id: 'c'), rule(id: 'd')];
      final result = AutoTask.prepareImportedAutoTasks(local, imported);
      expect(result.length, 2);
      expect(result[0].id, 'c');
      expect(result[0].customOrder, 4);
      expect(result[1].id, 'd');
      expect(result[1].customOrder, 5);
    });

    test('同 ID 保留本地排序与运行态', () {
      final local = [
        rule(id: 'a', customOrder: 7, lastRunAt: 999, lastResult: '旧结果'),
      ];
      final imported = [rule(id: 'a', cron: '0 4 * * *')];
      final result = AutoTask.prepareImportedAutoTasks(local, imported);
      expect(result.length, 1);
      expect(result.first.customOrder, 7);
      expect(result.first.lastRunAt, 999);
      expect(result.first.lastResult, '旧结果');
      // 配置字段取导入值
      expect(result.first.cron, '0 4 * * *');
    });

    test('导入列表同 ID 去重', () {
      final result = AutoTask.prepareImportedAutoTasks(
        const [],
        [rule(id: 'a'), rule(id: 'a', name: '重复')],
      );
      expect(result.length, 1);
      expect(result.first.name, '重复');
    });

    test('本地为空时从 0 开始编号', () {
      final result = AutoTask.prepareImportedAutoTasks(
        const [],
        [rule(id: 'a'), rule(id: 'b')],
      );
      expect(result[0].customOrder, 0);
      expect(result[1].customOrder, 1);
    });
  });
}
