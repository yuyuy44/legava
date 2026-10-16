/// 五段 Cron 表达式解析与下次触发计算 - 对应原项目 utils/CronSchedule.kt
///
/// 支持语法（每段）：
/// - `*` 全量
/// - `a` 单值
/// - `a-b` 区间
/// - `*/n` 全量步 n
/// - `a/n` 从 a 到上限步 n
/// - `a-b/n` 区间步 n
/// - 逗号组合（如 `1,15,30`）
///
/// 日/周匹配语义（对齐标准 cron 与上游）：任一段以 `*` 开头时取 AND，
/// 否则取 OR；周字段 0 与 7 均表示周日。
library;

import 'dart:math' as math;

/// Cron 调度表
class CronSchedule {
  /// 已允许的分钟（索引 0-59）
  final List<bool> minutes;

  /// 已允许的小时（索引 0-23）
  final List<bool> hours;

  /// 已允许的日（索引 1-31，索引 0 闲置）
  final List<bool> daysOfMonth;

  /// 已允许的月（索引 1-12，索引 0 闲置）
  final List<bool> months;

  /// 已允许的周（索引 0-6，0=周日）
  final List<bool> daysOfWeek;

  /// 日字段是否以 * 开头
  final bool domStartsWithStar;

  /// 周字段是否以 * 开头
  final bool dowStartsWithStar;

  const CronSchedule({
    required this.minutes,
    required this.hours,
    required this.daysOfMonth,
    required this.months,
    required this.daysOfWeek,
    required this.domStartsWithStar,
    required this.dowStartsWithStar,
  });

  /// 搜索天数上限（对应上游 MAX_DAYS = 8 * 366）
  static const int maxSearchDays = 8 * 366;

  /// 解析五段 Cron 表达式；非法返回 null（对应上游 parse）
  static CronSchedule? parse(String expression) {
    final parts = expression.trim().split(RegExp(r'\s+'));
    if (parts.length != 5) return null;
    if (parts.any((p) => p.trim().isEmpty)) return null;
    final minute = _parseField(parts[0], 0, 59);
    final hour = _parseField(parts[1], 0, 23);
    final dayOfMonth = _parseField(parts[2], 1, 31);
    final month = _parseField(parts[3], 1, 12);
    final dayOfWeek = _parseField(parts[4], 0, 7, mapSundayToZero: true);
    final fields = [minute, hour, dayOfMonth, month, dayOfWeek];
    if (fields.any((f) => f.allowed == null)) return null;
    return CronSchedule(
      minutes: minute.allowed!,
      hours: hour.allowed!,
      daysOfMonth: dayOfMonth.allowed!,
      months: month.allowed!,
      daysOfWeek: dayOfWeek.allowed!,
      domStartsWithStar: dayOfMonth.startsWithStar,
      dowStartsWithStar: dayOfWeek.startsWithStar,
    );
  }

  /// 计算 [fromEpochMs] 之后的下一次触发时间（毫秒时间戳）
  ///
  /// 从 from 的下一分钟（秒/毫秒清零）起逐日查找第一个匹配时刻；
  /// 超过 [maxSearchDays] 天仍未匹配返回 null（对应上游 nextTimeAfter）。
  int? nextTimeAfter(int fromEpochMs) {
    final from = DateTime.fromMillisecondsSinceEpoch(fromEpochMs, isUtc: false);
    // 阈值：下一分钟整点（本地时区）
    var threshold = DateTime(
      from.year,
      from.month,
      from.day,
      from.hour,
      from.minute,
    ).add(const Duration(minutes: 1));

    var date = DateTime(threshold.year, threshold.month, threshold.day);
    for (var i = 0; i < maxSearchDays; i++) {
      final candidate = _firstOnDate(date, threshold);
      if (candidate != null) return candidate.millisecondsSinceEpoch;
      date = DateTime(date.year, date.month, date.day + 1);
    }
    return null;
  }

  /// 指定日期内第一个不早于 [threshold] 的匹配时刻
  DateTime? _firstOnDate(DateTime date, DateTime threshold) {
    if (!months[date.month]) return null;
    final domMatch = daysOfMonth[date.day];
    // Dart: weekday 1=周一..7=周日 → cron: 0=周日..6=周六
    final dowMatch = daysOfWeek[date.weekday % 7];
    final dayMatches = (domStartsWithStar || dowStartsWithStar)
        ? domMatch && dowMatch
        : domMatch || dowMatch;
    if (!dayMatches) return null;

    DateTime? first;
    for (var hour = 0; hour < hours.length; hour++) {
      if (!hours[hour]) continue;
      for (var minute = 0; minute < minutes.length; minute++) {
        if (!minutes[minute]) continue;
        final candidate = DateTime(
          date.year,
          date.month,
          date.day,
          hour,
          minute,
        );
        if (!candidate.isBefore(threshold) &&
            (first == null || candidate.isBefore(first))) {
          first = candidate;
        }
      }
    }
    return first;
  }

  /// 字段解析结果
  static const _none = _Field(null, false);

  static _Field _parseField(
    String text,
    int min,
    int max, {
    bool mapSundayToZero = false,
  }) {
    if (text.trim().isEmpty || text.contains('?')) return _none;
    final allowed = List<bool>.filled(max + 1, false);
    for (final segment in text.split(',')) {
      if (segment.trim().isEmpty) return _none;
      final stepParts = segment.split('/');
      if (stepParts.length > 2) return _none;
      final step = stepParts.length == 1
          ? 1
          : int.tryParse(stepParts[1].trim());
      if (step == null || step <= 0) return _none;
      final base = stepParts[0].trim();
      int rangeStart;
      int rangeEnd;
      if (base == '*') {
        rangeStart = min;
        rangeEnd = max;
      } else if (base.split('-').length == 2 && !base.startsWith('-')) {
        final values = base.split('-');
        final start = int.tryParse(values[0].trim());
        final end = int.tryParse(values[1].trim());
        if (start == null || end == null) return _none;
        if (start < min || start > max || end < min || end > max || start > end) {
          return _none;
        }
        rangeStart = start;
        rangeEnd = end;
      } else if (base.contains('-')) {
        return _none;
      } else {
        final value = int.tryParse(base);
        if (value == null || value < min || value > max) return _none;
        // `a/n` 语义：从 a 到上限步 n（对应上游 stepParts.size == 2 分支）
        rangeStart = value;
        rangeEnd = stepParts.length == 2 ? max : value;
      }
      for (
        var rawValue = rangeStart;
        rawValue <= rangeEnd;
        rawValue += step,
      ) {
        final value = (mapSundayToZero && rawValue == 7) ? 0 : rawValue;
        allowed[value] = true;
      }
    }
    if (!allowed.any((v) => v)) return _none;
    return _Field(allowed, text.startsWith('*'));
  }
}

class _Field {
  final List<bool>? allowed;
  final bool startsWithStar;

  const _Field(this.allowed, this.startsWithStar);
}

/// Cron 工具：到期判定（对应上游 AutoTaskSchedulePolicy）
class AutoTaskSchedulePolicy {
  /// 首次运行宽限（毫秒）：从未运行的任务在 now - 宽限 之后即视为可运行
  /// （对应上游 FIRST_RUN_GRACE_MS = 5 分钟）
  static const int firstRunGraceMs = 5 * 60 * 1000;

  /// 单条任务的基础时间（对应上游 baseTime）
  ///
  /// 已运行过取 lastRunAt；从未运行取 now - 宽限。
  static int baseTime(int lastRunAt, int now) =>
      lastRunAt > 0 ? lastRunAt : now - firstRunGraceMs;

  /// 到期任务（对应上游 dueRules）
  static List<T> dueRules<T extends Object>(
    List<T> rules,
    int now, {
    required bool Function(T) isEnabled,
    required String? Function(T) cronOf,
    required int Function(T) lastRunAtOf,
  }) {
    return rules.where((rule) {
      if (!isEnabled(rule)) return false;
      final schedule = CronSchedule.parse(cronOf(rule) ?? '');
      if (schedule == null) return false;
      final next = schedule.nextTimeAfter(baseTime(lastRunAtOf(rule), now));
      return next != null && next <= now;
    }).toList();
  }

  /// 全部已启用任务的下次触发时间（最小值，对应上游 nextDueAt）
  static int? nextDueAt<T extends Object>(
    List<T> rules,
    int now, {
    required bool Function(T) isEnabled,
    required String? Function(T) cronOf,
    required int Function(T) lastRunAtOf,
  }) {
    int? min;
    for (final rule in rules) {
      if (!isEnabled(rule)) continue;
      final schedule = CronSchedule.parse(cronOf(rule) ?? '');
      if (schedule == null) continue;
      final next = schedule.nextTimeAfter(baseTime(lastRunAtOf(rule), now));
      if (next == null) continue;
      final clamped = math.max(next, now);
      if (min == null || clamped < min) min = clamped;
    }
    return min;
  }

  /// 批量执行后的下次触发时间（对应上游 nextAfterBatchAt）
  static int? nextAfterBatchAt<T extends Object>(
    List<T> rules,
    int now, {
    required bool Function(T) isEnabled,
    required String? Function(T) cronOf,
  }) {
    int? min;
    for (final rule in rules) {
      if (!isEnabled(rule)) continue;
      final schedule = CronSchedule.parse(cronOf(rule) ?? '');
      if (schedule == null) continue;
      final next = schedule.nextTimeAfter(now);
      if (next == null) continue;
      if (min == null || next < min) min = next;
    }
    return min;
  }
}
