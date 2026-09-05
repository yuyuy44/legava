import 'package:test/test.dart';
import 'package:legava_flutter/utils/time_utils.dart';
import '../helpers/i18n_test_helper.dart';

void main() {
  setUpAll(initTestI18n);

  group('TimeUtils', () {
    group('formatTimestamp', () {
      test('formats known timestamp', () {
        // 2023-01-01 00:00:00 UTC
        final timestamp = DateTime.utc(2023, 1, 1).millisecondsSinceEpoch;
        final result = TimeUtils.formatTimestamp(timestamp, pattern: 'yyyy-MM-dd');
        expect(result, '2023-01-01');
      });

      test('empty result for invalid', () {
        // This should not crash
        final result = TimeUtils.formatTimestamp(0);
        expect(result, isNotNull);
      });
    });

    group('getCurrentTimestamp', () {
      test('returns current time in milliseconds', () {
        final before = DateTime.now().millisecondsSinceEpoch;
        final result = TimeUtils.getCurrentTimestamp();
        final after = DateTime.now().millisecondsSinceEpoch;
        expect(result, greaterThanOrEqualTo(before));
        expect(result, lessThanOrEqualTo(after));
      });
    });

    group('isToday', () {
      test('current time is today', () {
        expect(TimeUtils.isToday(DateTime.now().millisecondsSinceEpoch), true);
      });

      test('yesterday is not today', () {
        final yesterday = DateTime.now().subtract(const Duration(days: 1));
        expect(TimeUtils.isToday(yesterday.millisecondsSinceEpoch), false);
      });
    });

    group('isYesterday', () {
      test('yesterday is yesterday', () {
        final yesterday = DateTime.now().subtract(const Duration(days: 1));
        expect(TimeUtils.isYesterday(yesterday.millisecondsSinceEpoch), true);
      });

      test('today is not yesterday', () {
        expect(TimeUtils.isYesterday(DateTime.now().millisecondsSinceEpoch), false);
      });
    });

    group('formatRelativeTime', () {
      test('just now for recent', () {
        final now = DateTime.now().millisecondsSinceEpoch;
        expect(TimeUtils.formatRelativeTime(now), '刚刚');
      });

      test('minutes ago', () {
        final fiveMinAgo = DateTime.now().subtract(const Duration(minutes: 5)).millisecondsSinceEpoch;
        final result = TimeUtils.formatRelativeTime(fiveMinAgo);
        expect(result, contains('分钟前'));
      });

      test('hours ago', () {
        final twoHoursAgo = DateTime.now().subtract(const Duration(hours: 2)).millisecondsSinceEpoch;
        final result = TimeUtils.formatRelativeTime(twoHoursAgo);
        expect(result, contains('小时前'));
      });
    });

    group('daysBetween', () {
      test('same day is 0', () {
        final now = DateTime.now().millisecondsSinceEpoch;
        expect(TimeUtils.daysBetween(now, now), 0);
      });

      test('one day apart', () {
        final from = DateTime(2023, 1, 1).millisecondsSinceEpoch;
        final to = DateTime(2023, 1, 2).millisecondsSinceEpoch;
        expect(TimeUtils.daysBetween(from, to), 1);
      });
    });

    group('formatDuration', () {
      test('formats seconds only', () {
        expect(TimeUtils.formatDuration(45), '00:45');
      });

      test('formats minutes and seconds', () {
        expect(TimeUtils.formatDuration(125), '02:05');
      });

      test('formats hours, minutes and seconds', () {
        expect(TimeUtils.formatDuration(3661), '01:01:01');
      });

      test('zero duration', () {
        expect(TimeUtils.formatDuration(0), '00:00');
      });
    });

    group('getWeekday', () {
      test('returns Chinese weekday name', () {
        // Monday = 2023-01-02
        final monday = DateTime(2023, 1, 2).millisecondsSinceEpoch;
        expect(TimeUtils.getWeekday(monday), '星期一');
      });
    });

    group('parseDate', () {
      test('parses valid date string', () {
        final result = TimeUtils.parseDate('2023-01-15');
        expect(result, isNotNull);
        expect(result!.year, 2023);
        expect(result.month, 1);
        expect(result.day, 15);
      });

      test('returns null for invalid date', () {
        final result = TimeUtils.parseDate('not a date');
        expect(result, isNull);
      });
    });

    group('getTodayStartTimestamp', () {
      test('returns timestamp at midnight', () {
        final result = TimeUtils.getTodayStartTimestamp();
        final date = DateTime.fromMillisecondsSinceEpoch(result);
        expect(date.hour, 0);
        expect(date.minute, 0);
        expect(date.second, 0);
      });
    });
  });
}
