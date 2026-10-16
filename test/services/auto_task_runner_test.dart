import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/auto_task_rule.dart';
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/services/auto_task_runner.dart';

/// 定时任务执行器测试（对应上游 AutoTaskRunner/AutoTaskProtocol 行为）
void main() {
  group('AutoTaskRunner.normalizeScript', () {
    test('剥离 @js: 前缀', () {
      expect(AutoTaskRunner.normalizeScript('@js:1+1'), '1+1');
      expect(AutoTaskRunner.normalizeScript('@JS:  1+1  '), '1+1');
    });

    test('剥离 <js> 包装', () {
      expect(AutoTaskRunner.normalizeScript('<js>1+1</js>'), '1+1');
      expect(AutoTaskRunner.normalizeScript('<JS> 1+1 </JS>'), '1+1');
    });

    test('普通脚本原样返回', () {
      expect(AutoTaskRunner.normalizeScript('({"type":"notify"})'), '({"type":"notify"})');
      expect(AutoTaskRunner.normalizeScript('  1+1  '), '1+1');
    });
  });

  group('AutoTaskRunner.buildSource', () {
    test('任务书源 URL 带前缀，字段透传', () {
      final task = AutoTaskRule(
        id: 'abc',
        name: '任务',
        loginUrl: 'https://a.com/login',
        header: '{"ua":"x"}',
        comment: '备注',
      );
      final source = AutoTaskRunner.buildSource(task);
      expect(source.bookSourceUrl, 'auto_task:abc');
      expect(source.bookSourceName, '任务');
      expect(source.loginUrl, 'https://a.com/login');
      expect(source.header, '{"ua":"x"}');
      expect(source.bookSourceComment, '备注');
      expect(source.enabledCookieJar, true);
    });
  });

  group('AutoTaskProtocol.parseActions', () {
    test('null 与空返回 null', () {
      expect(AutoTaskProtocol.parseActions(null), isNull);
      expect(AutoTaskProtocol.parseActions(''), isNull);
      expect(AutoTaskProtocol.parseActions('null'), isNull);
    });

    test('动作数组', () {
      final actions = AutoTaskProtocol.parseActions(
        '[{"type":"refreshToc","bookUrl":"u1"},{"type":"notify"}]',
      );
      expect(actions, isNotNull);
      expect(actions!.length, 2);
      expect(actions.first['type'], 'refreshToc');
      expect(actions.first['bookUrl'], 'u1');
    });

    test('单个动作对象', () {
      final actions = AutoTaskProtocol.parseActions('{"type":"refreshToc"}');
      expect(actions!.length, 1);
      expect(actions.first['type'], 'refreshToc');
    });

    test('{actions:[...]} 包装', () {
      final actions = AutoTaskProtocol.parseActions(
        '{"actions":[{"type":"notify"},{"type":"refreshToc","bookUrl":"u2"}]}',
      );
      expect(actions!.length, 2);
      expect(actions[1]['bookUrl'], 'u2');
    });

    test('无 type 的对象返回 null', () {
      expect(AutoTaskProtocol.parseActions('{"foo":1}'), isNull);
    });

    test('非法 JSON 返回 null', () {
      expect(AutoTaskProtocol.parseActions('not json'), isNull);
    });

    test('普通字符串归一化为 JSON 字符串后解析失败返回 null', () {
      // 字符串会被 jsonEncode 成带引号的文本，再解析得到 String（非 List/Map）
      expect(AutoTaskProtocol.parseActions('hello'), isNull);
    });
  });

  group('AutoTaskProtocol 章节统计', () {
    BookChapter chapter(String url, {bool isVolume = false}) =>
        BookChapter(url: url, isVolume: isVolume);

    test('countNewChapters 只数非卷章节且不为负', () {
      final before = [chapter('a'), chapter('v', isVolume: true), chapter('b')];
      final after = [
        chapter('a'),
        chapter('v', isVolume: true),
        chapter('b'),
        chapter('c'),
        chapter('d'),
      ];
      expect(AutoTaskProtocol.countNewChapters(before, after), 2);
      expect(AutoTaskProtocol.countNewChapters(after, before), 0);
    });

    test('newContentChapters 取末尾新增且跳过卷', () {
      final before = [chapter('a'), chapter('b')];
      final after = [
        chapter('a'),
        chapter('b'),
        chapter('v', isVolume: true),
        chapter('c'),
        chapter('d'),
      ];
      final newChapters = AutoTaskProtocol.newContentChapters(before, after);
      expect(newChapters.length, 2);
      expect(newChapters.map((c) => c.url).toList(), ['c', 'd']);
    });

    test('无新增时返回空', () {
      final chapters = [chapter('a'), chapter('b')];
      expect(AutoTaskProtocol.newContentChapters(chapters, chapters), isEmpty);
    });
  });

  group('AutoTaskProtocol 通知裁剪', () {
    test('标题超长截断到 200', () {
      final title = 'x' * 500;
      expect(AutoTaskProtocol.trimNotificationTitle(title).length, 200);
    });

    test('内容超长截断到 4000', () {
      final content = 'x' * 5000;
      expect(AutoTaskProtocol.trimNotificationContent(content).length, 4000);
    });

    test('未超长原样返回', () {
      expect(AutoTaskProtocol.trimNotificationTitle('短标题'), '短标题');
    });
  });

  group('AutoTaskLogFormatter', () {
    test('成功日志含 [OK]/Elapsed/动作/结果', () {
      final log = AutoTaskLogFormatter.success(
        DateTime(2026, 10, 16, 12, 30, 45).millisecondsSinceEpoch,
        1500,
        ['书A: +2', '书B: +1'],
        '书A: +2 | 书B: +1',
      );
      expect(log, contains('[OK] 2026-10-16 12:30:45'));
      expect(log, contains('Elapsed: 1500ms'));
      expect(log, contains('- 书A: +2'));
      expect(log, contains('- 书B: +1'));
      // 结果与动作拼接一致时不重复输出
      expect(log, isNot(contains('Result:')));
    });

    test('成功日志的结果与动作不同时输出 Result', () {
      final log = AutoTaskLogFormatter.success(
        DateTime(2026, 10, 16, 12, 0).millisecondsSinceEpoch,
        10,
        ['书A: +2'],
        '其他摘要',
      );
      expect(log, contains('Result: 其他摘要'));
    });

    test('失败日志含 [ERROR]', () {
      final log = AutoTaskLogFormatter.failure(
        DateTime(2026, 10, 16, 9, 5).millisecondsSinceEpoch,
        'boom',
      );
      expect(log, contains('[ERROR] 2026-10-16 09:05:00'));
      expect(log, contains('boom'));
    });

    test('日志超长截断到 4000', () {
      final log = AutoTaskLogFormatter.success(
        DateTime(2026).millisecondsSinceEpoch,
        0,
        ['x' * 5000],
        null,
      );
      expect(log.length, 4000);
    });
  });
}
