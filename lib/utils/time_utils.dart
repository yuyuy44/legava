import 'package:intl/intl.dart';
import 'package:legava_flutter/utils/app_i18n.dart';

/// 时间工具类 - 对应原 Android 项目的 TimeUtils.kt
class TimeUtils {
  /// 日期转换（昨天、今天、明天）
  static String dateConvert(String source, String pattern) {
    try {
      final format = DateFormat(pattern);
      final date = format.parse(source);
      final now = DateTime.now();
      final diff = now.difference(date);
      
      final diffSeconds = diff.inSeconds.abs();
      final diffMinutes = diff.inMinutes.abs();
      final diffHours = diff.inHours.abs();
      final diffDays = diff.inDays.abs();
      
      // 如果没有时间部分
      if (date.hour == 0 && date.minute == 0) {
        if (diffDays == 0) {
          return AppI18n.t('today');
        } else if (diffDays == 1) {
          return AppI18n.t('yesterday');
        } else {
          return DateFormat('yyyy-MM-dd').format(date);
        }
      }

      if (diffSeconds < 60) {
        return AppI18n.t('seconds_ago').replaceAll('%s', '$diffSeconds');
      } else if (diffMinutes < 60) {
        return AppI18n.t('minutes_ago').replaceAll('%s', '$diffMinutes');
      } else if (diffHours < 24) {
        return AppI18n.t('hours_ago').replaceAll('%s', '$diffHours');
      } else if (diffDays < 2) {
        return AppI18n.t('yesterday');
      } else {
        return DateFormat('yyyy-MM-dd').format(date);
      }
    } catch (e) {
      return '';
    }
  }

  /// 格式化时间戳为日期字符串
  static String formatTimestamp(int timestamp, {String pattern = 'yyyy-MM-dd HH:mm:ss'}) {
    try {
      final date = DateTime.fromMillisecondsSinceEpoch(timestamp);
      return DateFormat(pattern).format(date);
    } catch (e) {
      return '';
    }
  }

  /// 获取当前时间戳（毫秒）
  static int getCurrentTimestamp() {
    return DateTime.now().millisecondsSinceEpoch;
  }

  /// 获取今天的开始时间戳
  static int getTodayStartTimestamp() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return today.millisecondsSinceEpoch;
  }

  /// 获取昨天的开始时间戳
  static int getYesterdayStartTimestamp() {
    final now = DateTime.now();
    final yesterday = DateTime(now.year, now.month, now.day - 1);
    return yesterday.millisecondsSinceEpoch;
  }

  /// 判断是否是今天
  static bool isToday(int timestamp) {
    final date = DateTime.fromMillisecondsSinceEpoch(timestamp);
    final now = DateTime.now();
    return date.year == now.year && 
           date.month == now.month && 
           date.day == now.day;
  }

  /// 判断是否是昨天
  static bool isYesterday(int timestamp) {
    final date = DateTime.fromMillisecondsSinceEpoch(timestamp);
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    return date.year == yesterday.year && 
           date.month == yesterday.month && 
           date.day == yesterday.day;
  }

  /// 格式化相对时间
  static String formatRelativeTime(int timestamp) {
    final now = DateTime.now();
    final date = DateTime.fromMillisecondsSinceEpoch(timestamp);
    final diff = now.difference(date);
    
    if (diff.inSeconds < 60) {
      return AppI18n.t('just_now');
    } else if (diff.inMinutes < 60) {
      return AppI18n.t('minutes_ago').replaceAll('%s', '${diff.inMinutes}');
    } else if (diff.inHours < 24) {
      return AppI18n.t('hours_ago').replaceAll('%s', '${diff.inHours}');
    } else if (diff.inDays < 7) {
      return AppI18n.t('days_ago').replaceAll('%s', '${diff.inDays}');
    } else {
      return DateFormat('yyyy-MM-dd').format(date);
    }
  }

  /// 计算两个时间戳之间的天数差
  static int daysBetween(int fromTimestamp, int toTimestamp) {
    final from = DateTime.fromMillisecondsSinceEpoch(fromTimestamp);
    final to = DateTime.fromMillisecondsSinceEpoch(toTimestamp);
    
    final fromDay = DateTime(from.year, from.month, from.day);
    final toDay = DateTime(to.year, to.month, to.day);
    
    return toDay.difference(fromDay).inDays;
  }

  /// 格式化持续时间（秒转时分秒）
  static String formatDuration(int seconds) {
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final secs = seconds % 60;
    
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
    } else {
      return '${minutes.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
    }
  }

  /// 获取星期几
  static String getWeekday(int timestamp) {
    final date = DateTime.fromMillisecondsSinceEpoch(timestamp);
    const weekdays = [
      'weekday_monday',
      'weekday_tuesday',
      'weekday_wednesday',
      'weekday_thursday',
      'weekday_friday',
      'weekday_saturday',
      'weekday_sunday',
    ];
    return AppI18n.t(weekdays[date.weekday - 1]);
  }

  /// 解析日期字符串
  static DateTime? parseDate(String dateString, {String pattern = 'yyyy-MM-dd'}) {
    try {
      return DateFormat(pattern).parse(dateString);
    } catch (e) {
      return null;
    }
  }
}
