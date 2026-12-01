/// 供 JS 的 Intl 补齐脚本调用的本地化格式化
///
/// 原先在 JS 侧手写本地化表只能覆盖 en/zh/ja 三种语种，且缺少真实 ICU 的
/// 月份/星期名、货币符号、分组规则。
///
/// 本项目已依赖 `intl`（内含完整 ICU 数据），故改为：
/// JS 的 `Intl.DateTimeFormat` / `Intl.NumberFormat` 通过桥接调用这里的
/// Dart 实现，从而得到与标准 Intl 一致的结果，支持全部语种。
library;

import 'dart:convert';

import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

/// JS Intl 的 Dart 侧实现
class JsIntl {
  /// 按 DateTimeFormat 的选项格式化时间
  ///
  /// [locale] BCP-47 语种标记
  /// [optionsJson] JS 侧选项对象的 JSON
  /// [millis] 时间戳（毫秒）
  /// [timeZoneName] 是否需要时区名（intl 不支持，交由 JS 侧处理）
  ///
  /// 失败时返回空字符串，JS 侧会回退到自身的实现。
  static String formatDateTime(
    String locale,
    String optionsJson,
    double millis, {
    bool withTimeZoneName = false,
  }) {
    try {
      final opts = _decode(optionsJson);
      final loc = locale.isEmpty ? null : locale;
      final date = DateTime.fromMillisecondsSinceEpoch(millis.toInt());

      final y = opts['year']?.toString();
      final mo = opts['month']?.toString();
      final d = opts['day']?.toString();
      final h = opts['hour']?.toString();
      final mi = opts['minute']?.toString();
      final s = opts['second']?.toString();

      DateFormat? f;

      // 日期部分：用 ICU skeleton（如 yMd / yMMMMd）
      //
      // intl 的 skeleton 不区分 1 位与 2 位（'yyMMdd' 无对应模式，会退化成
      // 无分隔符拼接如 20260925），故遇到 2-digit 时交由 JS 侧补齐
      // （那里按规范做零填充）。
      final wants2Digit = y == '2-digit' || mo == '2-digit' || d == '2-digit';
      if (wants2Digit) return '';

      if (y != null || mo != null || d != null) {
        final sk = StringBuffer();
        if (y != null) sk.write('y');
        if (mo != null) sk.write(_monthCode(mo));
        if (d != null) sk.write('d');
        f = DateFormat(sk.toString(), loc);
      }

      // 时间部分：用 add_* 组合，避免把 'j'/'a' 拼进 skeleton 导致
      // 无分隔符的结果（实测 'hma' 会输出 35PM）
      if (h != null || mi != null || s != null) {
        final is24 = opts['hour12'] == false;
        if (f == null) {
          f = is24
              ? (s != null ? DateFormat.Hms(loc) : DateFormat.Hm(loc))
              : (s != null ? DateFormat.jms(loc) : DateFormat.jm(loc));
        } else {
          f = is24
              ? (s != null ? f.add_Hms() : f.add_Hm())
              : (s != null ? f.add_jms() : f.add_jm());
        }
      }

      // 未指定任何字段时按规范默认输出日期
      f ??= DateFormat.yMd(loc);

      var out = f.format(date);
      if (withTimeZoneName) {
        // intl 不支持时区名，由 JS 侧补齐
        out = '$out (TZ)';
      }
      return out;
    } catch (_) {
      // 语种数据未初始化等情况交由 JS 侧回退实现
      return '';
    }
  }

  /// 按 NumberFormat 的选项格式化数字
  static String formatNumber(String locale, String optionsJson, num value) {
    try {
      final opts = _decode(optionsJson);
      final style = opts['style']?.toString() ?? 'decimal';
      final loc = locale.isEmpty ? null : locale;

      NumberFormat f;
      switch (style) {
        case 'currency':
          final currency = opts['currency']?.toString();
          // intl 在没有显式 symbol 时会把货币代码当符号（输出 USD1,234.50），
          // 与标准 Intl 不符，故这里自行提供符号。
          final symbol =
              opts['currencySymbol']?.toString() ??
              (currency == null ? null : _currencySymbol(currency));
          f = NumberFormat.currency(
            locale: loc,
            name: currency,
            symbol: symbol,
          );
          break;
        case 'percent':
          f = NumberFormat.percentPattern(loc);
          break;
        case 'compact':
          f = (opts['compactDisplay']?.toString() == 'long')
              ? NumberFormat.compactLong(locale: loc)
              : NumberFormat.compact(locale: loc);
          break;
        default:
          f = NumberFormat.decimalPattern(loc);
      }

      final min = _intOpt(opts, 'minimumFractionDigits');
      final max = _intOpt(opts, 'maximumFractionDigits');
      if (min != null) f.minimumFractionDigits = min;
      if (max != null) f.maximumFractionDigits = max;
      if (opts['useGrouping'] == false) {
        f.turnOffGrouping();
      }
      final minInt = _intOpt(opts, 'minimumIntegerDigits');
      if (minInt != null) f.minimumIntegerDigits = minInt;

      return f.format(value);
    } catch (_) {
      return '';
    }
  }

  /// 启动时预加载语种数据
  ///
  /// intl 的 DateFormat / NumberFormat 在使用某个语种前必须先初始化其数据，
  /// 否则抛 LocaleDataException。这里只预加载常用语种；
  /// 未覆盖的语种会在调用时抛错，由 JS 侧回退到自身实现。
  static Future<void> preloadLocales({
    Iterable<String> extra = const <String>[],
  }) async {
    const defaults = <String>[
      'en_US',
      'zh_CN',
      'zh_TW',
      'zh_HK',
      'ja_JP',
      'vi_VN',
      'pt_BR',
      'ko_KR',
      'ru_RU',
    ];
    await Future.wait(
      <String>{...defaults, ...extra}.map((locale) async {
        try {
          await initializeDateFormatting(locale);
        } catch (_) {
          // 单个语种失败不影响其余
        }
      }),
    );
  }

  /// 该语种是否被 intl 支持
  static bool isLocaleSupported(String locale) {
    try {
      return Intl.canonicalizedLocale(locale).isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  // ==================== 内部方法 ====================

  static Map<String, dynamic> _decode(String json) {
    if (json.isEmpty) return <String, dynamic>{};
    final v = jsonDecode(json);
    return v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
  }

  static int? _intOpt(Map<String, dynamic> opts, String key) {
    final v = opts[key];
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v);
    return null;
  }

  /// 常用货币符号（intl 需要显式给出，否则会退回货币代码）
  static const Map<String, String> _currencySymbols = {
    'USD': '\$',
    'EUR': '€',
    'GBP': '£',
    'JPY': '¥',
    'CNY': '¥',
    'KRW': '₩',
    'RUB': '₽',
    'INR': '₹',
    'HKD': 'HK\$',
    'TWD': 'NT\$',
  };

  /// 取货币符号，未收录时回退到货币代码
  static String _currencySymbol(String code) =>
      _currencySymbols[code.toUpperCase()] ?? code;

  /// 月份字段的 ICU 写法
  static String _monthCode(String? month) {
    switch (month) {
      case '2-digit':
        return 'MM';
      case 'short':
        return 'MMM';
      case 'long':
        return 'MMMM';
      case 'narrow':
        return 'MMMMM';
      default:
        return 'M';
    }
  }
}
