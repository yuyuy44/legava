/// 阅读时长格式化，对齐上游 ReadRecordActivity.formatDuring(mss)。
/// readTime 字段存毫秒，不是秒；本函数所有除法都按毫秒处理。
library;

/// 各时间单位的文案由调用方按当前语言注入，避免工具层依赖 BuildContext。
class ReadDurationLabels {
  const ReadDurationLabels({
    required this.days,
    required this.hours,
    required this.minutes,
    required this.seconds,
    required this.zero,
  });

  /// 接收数值的 i18n 模板，例如 `(n) => I18nFmt.durationDaysFormat(n)`。
  final String Function(int value) days;
  final String Function(int value) hours;
  final String Function(int value) minutes;
  final String Function(int value) seconds;
  final String zero;
}

/// [useDays] 时小时折算成天；[showSeconds] 为 false 且已达小时级时省略秒。
String formatReadDuration(
  int milliseconds, {
  required bool useDays,
  required bool showSeconds,
  required ReadDurationLabels labels,
}) {
  if (milliseconds <= 0) return labels.zero;

  final totalHours = milliseconds ~/ 3600000;
  final days = useDays ? totalHours ~/ 24 : 0;
  final hours = useDays ? totalHours % 24 : totalHours;
  final minutes = milliseconds % 3600000 ~/ 60000;
  final seconds = milliseconds % 60000 ~/ 1000;

  final parts = <String>[];
  if (days > 0) parts.add(labels.days(days));
  if (hours > 0) parts.add(labels.hours(hours));
  if (minutes > 0) parts.add(labels.minutes(minutes));
  if (seconds > 0) {
    if (!showSeconds && (days > 0 || hours > 0)) return parts.join();
    parts.add(labels.seconds(seconds));
  }
  return parts.join().isEmpty ? labels.zero : parts.join();
}
