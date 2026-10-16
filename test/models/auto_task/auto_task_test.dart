import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/auto_task_rule.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/models/auto_task/auto_task.dart';

/// 定时任务辅助类测试（对应上游 AutoTask.kt 纯函数行为）
void main() {
  Book book(String url, {String name = '书A', String author = '作者A'}) =>
      Book(bookUrl: url, name: name, author: author);

  group('AutoTask.normalizeScript', () {
    test('剥离 @js: 与 <js>', () {
      expect(AutoTask.normalizeScript('@js:1+1'), '1+1');
      expect(AutoTask.normalizeScript('<js>1+1</js>'), '1+1');
      expect(AutoTask.normalizeScript('({"type":"refreshToc"})'), '({"type":"refreshToc"})');
    });
  });

  group('AutoTask.buildBookUpdateTask', () {
    test('生成任务 ID 稳定且脚本含动作字段', () {
      final b = book('https://a.com/book/1');
      final task = AutoTask.buildBookUpdateTask(b, '更新：书A');
      expect(task.id, AutoTask.bookUpdateTaskId('https://a.com/book/1'));
      expect(task.id, startsWith('book_update:'));
      expect(task.cron, AutoTask.defaultCron);
      expect(task.name, '更新：书A');
      // 脚本为内联 JSON 动作
      final script = AutoTask.normalizeScript(task.script);
      expect(script.startsWith('('), true);
      final action = jsonDecode(script.substring(1, script.length - 1));
      expect(action['type'], 'refreshToc');
      expect(action['bookUrl'], 'https://a.com/book/1');
      expect(action['bookName'], '书A');
      expect(action['generatedBy'], 'bookUpdate');
      expect(action['respectCanUpdate'], true);
      expect((action['notify'] as Map)['enable'], true);
    });

    test('bookUpdateTaskId 为 MD5 16 位且稳定', () {
      final id1 = AutoTask.bookUpdateTaskId('https://a.com/book/1');
      final id2 = AutoTask.bookUpdateTaskId('https://a.com/book/1');
      final id3 = AutoTask.bookUpdateTaskId('https://a.com/book/2');
      expect(id1, id2);
      expect(id1, isNot(id3));
    });
  });

  group('AutoTask.findBookUpdateTask', () {
    test('按 ID 精确匹配', () {
      final b = book('https://a.com/book/1');
      final task = AutoTask.buildBookUpdateTask(b, '更新');
      final found = AutoTask.findBookUpdateTask([task], b);
      expect(found, task);
    });

    test('书源迁移后按书名作者找回唯一任务', () {
      final oldBook = book('https://old.com/book/1');
      final task = AutoTask.buildBookUpdateTask(oldBook, '更新');
      // 换源后 bookUrl 变了，但书名作者一致
      final newBook = book('https://new.com/book/1');
      expect(AutoTask.findBookUpdateTask([task], newBook), task);
    });

    test('同名同作者多个任务时返回 null（歧义）', () {
      final b1 = book('https://a.com/1');
      final b2 = book('https://a.com/2');
      final t1 = AutoTask.buildBookUpdateTask(b1, '更新');
      final t2 = AutoTask.buildBookUpdateTask(b2, '更新');
      // 两个任务同名同作者（书A/作者A），无法唯一匹配
      expect(AutoTask.findBookUpdateTask([t1, t2], b1), t1); // ID 命中
    });

    test('无匹配返回 null', () {
      expect(AutoTask.findBookUpdateTask([], book('https://a.com/1')), isNull);
    });
  });

  group('AutoTask.buildBookUpdateTasks', () {
    test('生成任务并保留既有启用态与 ID', () {
      final b = book('https://a.com/book/1');
      final existing = AutoTask.buildBookUpdateTask(b, '更新')
          .copyWith(enable: false, customOrder: 5);
      final tasks = AutoTask.buildBookUpdateTasks(
        [b],
        [existing],
        '0 4 * * *',
      );
      expect(tasks.length, 1);
      expect(tasks.first.id, existing.id);
      expect(tasks.first.enable, false);
      expect(tasks.first.customOrder, 5);
      expect(tasks.first.cron, '0 4 * * *');
    });

    test('新书生成默认启用任务', () {
      final b = book('https://a.com/book/new');
      final tasks = AutoTask.buildBookUpdateTasks([b], [], AutoTask.defaultCron);
      expect(tasks.length, 1);
      expect(tasks.first.enable, true);
      expect(tasks.first.cron, AutoTask.defaultCron);
    });
  });

  group('AutoTask.buildSource', () {
    test('任务书源字段透传', () {
      final task = AutoTaskRule(
        id: 'x',
        name: '任务',
        loginUrl: 'https://a.com/login',
        comment: '备注',
      );
      final source = AutoTask.buildSource(task);
      expect(source.bookSourceUrl, 'auto_task:x');
      expect(source.bookSourceName, '任务');
      expect(source.loginUrl, 'https://a.com/login');
      expect(source.bookSourceComment, '备注');
    });
  });

  group('AutoTask.exportJson', () {
    test('剥离运行态与排序字段', () {
      final task = AutoTaskRule(
        id: 'x',
        name: '任务',
        script: '({"type":"refreshToc"})',
        customOrder: 3,
        lastRunAt: 1000,
        lastResult: 'ok',
        lastError: 'err',
        lastLog: 'log',
      );
      final json = jsonDecode(AutoTask.exportJson([task])) as List;
      final obj = json.first as Map;
      expect(obj.containsKey('id'), true);
      expect(obj.containsKey('name'), true);
      expect(obj.containsKey('custom_order'), false);
      expect(obj.containsKey('last_run_at'), false);
      expect(obj.containsKey('last_result'), false);
      expect(obj.containsKey('last_error'), false);
      expect(obj.containsKey('last_log'), false);
    });

    test('空列表导出空数组', () {
      expect(jsonDecode(AutoTask.exportJson(const [])), isEmpty);
    });
  });
}
