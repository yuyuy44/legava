import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/auto_task_rule.dart';
import 'package:legava/models/auto_task/cron_schedule.dart';

/// CronSchedule 测试（对应上游 CronSchedule/AutoTaskSchedulePolicy 行为）
void main() {
  /// 本地时间构造辅助（避免时区歧义）
  DateTime local(int year, int month, int day, [int hour = 0, int minute = 0]) =>
      DateTime(year, month, day, hour, minute);

  group('CronSchedule.parse 合法性', () {
    test('五段默认表达式解析成功', () {
      expect(CronSchedule.parse('*/30 * * * *'), isNotNull);
      expect(CronSchedule.parse('0 4 * * *'), isNotNull);
      expect(CronSchedule.parse('30 4 1,15 * 0'), isNotNull);
    });

    test('段数不足或超长返回 null', () {
      expect(CronSchedule.parse('* * * *'), isNull);
      expect(CronSchedule.parse('* * * * * *'), isNull);
      expect(CronSchedule.parse(''), isNull);
      expect(CronSchedule.parse('   '), isNull);
    });

    test('? 不支持', () {
      expect(CronSchedule.parse('? * * * *'), isNull);
      expect(CronSchedule.parse('* * ? * *'), isNull);
    });

    test('越界值返回 null', () {
      expect(CronSchedule.parse('60 * * * *'), isNull);
      expect(CronSchedule.parse('* 24 * * *'), isNull);
      expect(CronSchedule.parse('* * 0 * *'), isNull);
      expect(CronSchedule.parse('* * * 13 *'), isNull);
      expect(CronSchedule.parse('* * * * 8'), isNull);
    });

    test('非法步进与区间返回 null', () {
      expect(CronSchedule.parse('*/0 * * * *'), isNull);
      expect(CronSchedule.parse('*/-1 * * * *'), isNull);
      expect(CronSchedule.parse('a/b * * * *'), isNull);
      expect(CronSchedule.parse('5-1 * * * *'), isNull);
      expect(CronSchedule.parse('1-2-3 * * * *'), isNull);
      expect(CronSchedule.parse('*/1/2 * * * *'), isNull);
      expect(CronSchedule.parse('* * * * 1-2-3'), isNull);
    });

    test('周日 0 与 7 等价', () {
      final sunday0 = CronSchedule.parse('0 0 * * 0')!;
      final sunday7 = CronSchedule.parse('0 0 * * 7')!;
      // 2026-10-18 是周日
      final from = local(2026, 10, 12).millisecondsSinceEpoch;
      expect(sunday0.nextTimeAfter(from), sunday7.nextTimeAfter(from));
    });
  });

  group('CronSchedule.nextTimeAfter', () {
    test('每 30 分钟：从 10:00 的下一分钟起推到 10:30', () {
      final schedule = CronSchedule.parse('*/30 * * * *')!;
      final from = local(2026, 10, 14, 10, 0).millisecondsSinceEpoch;
      final next = schedule.nextTimeAfter(from)!;
      expect(
        DateTime.fromMillisecondsSinceEpoch(next),
        local(2026, 10, 14, 10, 30),
      );
    });

    test('每 30 分钟：10:31 推到 11:00', () {
      final schedule = CronSchedule.parse('*/30 * * * *')!;
      final from = local(2026, 10, 14, 10, 31).millisecondsSinceEpoch;
      final next = schedule.nextTimeAfter(from)!;
      expect(
        DateTime.fromMillisecondsSinceEpoch(next),
        local(2026, 10, 14, 11, 0),
      );
    });

    test('每天 04:00：当天 04:00 已过则推次日', () {
      final schedule = CronSchedule.parse('0 4 * * *')!;
      final after = schedule.nextTimeAfter(
        local(2026, 10, 14, 5, 0).millisecondsSinceEpoch,
      )!;
      expect(
        DateTime.fromMillisecondsSinceEpoch(after),
        local(2026, 10, 15, 4, 0),
      );
      final before = schedule.nextTimeAfter(
        local(2026, 10, 14, 3, 0).millisecondsSinceEpoch,
      )!;
      expect(
        DateTime.fromMillisecondsSinceEpoch(before),
        local(2026, 10, 14, 4, 0),
      );
    });

    test('日与周任一匹配（OR）：周五或每月 1 号', () {
      // 0 0 1 * 5 = 每月1号 或 周五
      final schedule = CronSchedule.parse('0 0 1 * 5')!;
      // 2026-10-14 是周三；下一个匹配是 2026-10-16（周五）而非 11-01
      final next = schedule.nextTimeAfter(
        local(2026, 10, 14, 12, 0).millisecondsSinceEpoch,
      )!;
      expect(DateTime.fromMillisecondsSinceEpoch(next), local(2026, 10, 16));
    });

    test('日与周均匹配（AND，* 开头）：*/2 与周一', () {
      // 0 0 */2 * 1 = 奇数日（*/2 从 min=1 起）且 周一
      // 2026-10-14 是周三；下一个周一且奇数日是 2026-10-19
      final schedule = CronSchedule.parse('0 0 */2 * 1')!;
      final next = schedule.nextTimeAfter(
        local(2026, 10, 14, 12, 0).millisecondsSinceEpoch,
      )!;
      expect(DateTime.fromMillisecondsSinceEpoch(next), local(2026, 10, 19));
    });

    test('a/n 语义：5/15 分钟 = 5,20,35,50', () {
      final schedule = CronSchedule.parse('5/15 * * * *')!;
      final next = schedule.nextTimeAfter(
        local(2026, 10, 14, 10, 6).millisecondsSinceEpoch,
      )!;
      expect(
        DateTime.fromMillisecondsSinceEpoch(next),
        local(2026, 10, 14, 10, 20),
      );
    });

    test('a-b/n 语义：0-30/10 = 0,10,20,30', () {
      final schedule = CronSchedule.parse('0-30/10 * * * *')!;
      final next = schedule.nextTimeAfter(
        local(2026, 10, 14, 10, 5).millisecondsSinceEpoch,
      )!;
      expect(
        DateTime.fromMillisecondsSinceEpoch(next),
        local(2026, 10, 14, 10, 10),
      );
    });

    test('逗号组合：1,15,30', () {
      final schedule = CronSchedule.parse('1,15,30 * * * *')!;
      final next = schedule.nextTimeAfter(
        local(2026, 10, 14, 10, 2).millisecondsSinceEpoch,
      )!;
      expect(
        DateTime.fromMillisecondsSinceEpoch(next),
        local(2026, 10, 14, 10, 15),
      );
    });

    test('从不匹配的表达式（2 月 30 号）返回 null', () {
      final schedule = CronSchedule.parse('0 0 30 2 *')!;
      expect(
        schedule.nextTimeAfter(local(2026, 1, 1).millisecondsSinceEpoch),
        isNull,
      );
    });
  });

  group('AutoTaskSchedulePolicy', () {
    AutoTaskRule rule({
      String cron = '*/30 * * * *',
      bool enable = true,
      int lastRunAt = 0,
    }) {
      return AutoTaskRule(cron: cron, enable: enable, lastRunAt: lastRunAt);
    }

    test('baseTime：已运行取 lastRunAt，未运行取 now-宽限', () {
      const now = 1000000;
      expect(AutoTaskSchedulePolicy.baseTime(500, now), 500);
      expect(
        AutoTaskSchedulePolicy.baseTime(0, now),
        now - AutoTaskSchedulePolicy.firstRunGraceMs,
      );
    });

    test('dueRules：未运行任务在宽限后即到期', () {
      final rules = [rule()];
      final now = local(2026, 10, 14, 12, 0).millisecondsSinceEpoch;
      // 从未运行：baseTime = now-5min，nextTimeAfter 落在 12:00/12:30 之间 → 到期
      final due = AutoTaskSchedulePolicy.dueRules(
        rules,
        now,
        isEnabled: (r) => r.enable,
        cronOf: (r) => r.cron,
        lastRunAtOf: (r) => r.lastRunAt,
      );
      expect(due.length, 1);
    });

    test('dueRules：刚运行过且 30 分钟未到不到期', () {
      final now = local(2026, 10, 14, 12, 10).millisecondsSinceEpoch;
      final rules = [rule(lastRunAt: local(2026, 10, 14, 12, 5).millisecondsSinceEpoch)];
      final due = AutoTaskSchedulePolicy.dueRules(
        rules,
        now,
        isEnabled: (r) => r.enable,
        cronOf: (r) => r.cron,
        lastRunAtOf: (r) => r.lastRunAt,
      );
      expect(due, isEmpty);
    });

    test('dueRules：停用任务不到期', () {
      final now = local(2026, 10, 14, 12, 0).millisecondsSinceEpoch;
      final due = AutoTaskSchedulePolicy.dueRules(
        [rule(enable: false)],
        now,
        isEnabled: (r) => r.enable,
        cronOf: (r) => r.cron,
        lastRunAtOf: (r) => r.lastRunAt,
      );
      expect(due, isEmpty);
    });

    test('dueRules：非法 cron 不到期', () {
      final now = local(2026, 10, 14, 12, 0).millisecondsSinceEpoch;
      final due = AutoTaskSchedulePolicy.dueRules(
        [rule(cron: 'bad')],
        now,
        isEnabled: (r) => r.enable,
        cronOf: (r) => r.cron,
        lastRunAtOf: (r) => r.lastRunAt,
      );
      expect(due, isEmpty);
    });

    test('nextDueAt 取最小值且不早于 now', () {
      final now = local(2026, 10, 14, 12, 0).millisecondsSinceEpoch;
      final rules = [
        rule(cron: '0 13 * * *'),
        rule(cron: '0 14 * * *'),
      ];
      final next = AutoTaskSchedulePolicy.nextDueAt(
        rules,
        now,
        isEnabled: (r) => r.enable,
        cronOf: (r) => r.cron,
        lastRunAtOf: (r) => r.lastRunAt,
      )!;
      expect(
        DateTime.fromMillisecondsSinceEpoch(next),
        local(2026, 10, 14, 13, 0),
      );
    });

    test('nextDueAt 全停用返回 null', () {
      final now = local(2026, 10, 14, 12, 0).millisecondsSinceEpoch;
      expect(
        AutoTaskSchedulePolicy.nextDueAt(
          [rule(enable: false)],
          now,
          isEnabled: (r) => r.enable,
          cronOf: (r) => r.cron,
          lastRunAtOf: (r) => r.lastRunAt,
        ),
        isNull,
      );
    });

    test('nextAfterBatchAt 从 now 起算', () {
      final now = local(2026, 10, 14, 12, 0).millisecondsSinceEpoch;
      final next = AutoTaskSchedulePolicy.nextAfterBatchAt(
        [rule(cron: '0 13 * * *')],
        now,
        isEnabled: (r) => r.enable,
        cronOf: (r) => r.cron,
      )!;
      expect(
        DateTime.fromMillisecondsSinceEpoch(next),
        local(2026, 10, 14, 13, 0),
      );
    });
  });
}
