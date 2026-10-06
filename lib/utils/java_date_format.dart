/// `java.text.SimpleDateFormat` 的格式化（只实现 legava 需要的那一部分）
///
/// 书源 JS 的 `java.timeFormatUTC(time, format, sh)` 在原项目里是
///（`JsExtensions.kt:512`）：
///
/// ```kotlin
/// val utc = SimpleTimeZone(sh, "UTC")
/// return SimpleDateFormat(format, Locale.getDefault()).run {
///     timeZone = utc
///     format(Date(time))
/// }
/// ```
///
/// 三个语义必须对齐，缺一个都会静默给错结果：
///
/// 1. **`sh` 是毫秒偏移，不是小时**：`SimpleTimeZone(sh, "UTC")` 的第一个参数是
///    `rawOffset`，单位毫秒。`.add(Duration(hours: sh ~/ 3600000))` 会把
///    `+05:30`（印度）、`+05:45`（尼泊尔）、`-03:30`（纽芬兰）砍成整小时。
/// 2. **时区字段要自己补**：intl 的 `DateFormat` 对 `Z` / `z` / `X` 一律输出
///    **空串**（实测 intl 0.20），而 JDK 会输出 `+0800` / `UTC` / `+08:00`。
///    好在偏移就是 [offsetMillis]，可以替成字面量。
/// 3. **替换时要跳过单引号字面量**：`'Z'` 是字母 Z 本身，不是时区字段。
///
/// 背景见 `legava_architecture_review.md` 待办 35。
///
/// 更早的历史（2026-09-26）：`timeFormatUTC` 原来是 7 个占位符的手写替换，
/// 表外的原样输出——`SSS` 会被替换三遍、`yy`/`M`/`d`/`H` 原样输出成 "yy"/"M"、
/// `E`/`a`/`Z`/`D` 完全不支持。那一版已经换成 intl 的 [DateFormat]，
/// 常见 pattern 实测与改前输出一致（纯修复）。本文件是在那之上再补
/// 「偏移单位」与「时区字段」两块。
library;

import 'package:intl/intl.dart';

/// `java.text.SimpleDateFormat` 的格式化
class JavaDateFormat {
  const JavaDateFormat._();

  /// 按 [pattern] 格式化毫秒时间戳 [millis]，时区是固定偏移 [offsetMillis]
  ///
  /// 对应 `SimpleDateFormat(format, Locale.getDefault())` +
  /// `setTimeZone(SimpleTimeZone(offsetMillis, "UTC"))`。
  ///
  /// 非法 pattern 会抛（[FormatException] / intl 自己的异常），调用方按需兜住
  /// ——`SimpleDateFormat` 对非法 pattern 抛的是 `IllegalArgumentException`，
  /// 原项目 `timeFormatUTC` 的调用方同样要处理。
  /// [firstDayOfWeek] 对应 `GregorianCalendar` 的 `firstDayOfWeek`
  /// （Java 编号：SUNDAY=1 … SATURDAY=7）。只影响 `w` / `W` / `Y`。
  /// JDK 25 实测：zh_CN 是 2（周一），en_US 是 1（周日）；
  /// 两者的 `minimalDaysInFirstWeek` 都是 1。
  static String formatWithOffset(
    int millis,
    String pattern,
    int offsetMillis, {
    int firstDayOfWeek = 1,
  }) {
    final shifted = DateTime.fromMillisecondsSinceEpoch(
      millis,
      isUtc: true,
    ).add(Duration(milliseconds: offsetMillis));
    return DateFormat(
      _substituteUnsupportedFields(
        pattern,
        offsetMillis,
        shifted,
        firstDayOfWeek,
      ),
    ).format(shifted);
  }

  /// 把 pattern 里 intl 不支持的字段替换成字面量
  ///
  /// 两类：
  /// - 时区字段 `Z` / `z` / `X`；
  /// - 周相关字段 `w`（年中的周）/ `W`（月中的周）/ `F`（月中第几个周几）/
  ///   `u`（周几编号，1=周一）/ `Y`（周所属的年）。intl 不支持这几个，
  ///   **直接透传会把字母原样输出**（`yyyy-MM-dd-w` 会渲染出 `...-w`）。
  ///
  /// 单引号包起来的部分是字面量，原样保留（`'Z'` 就是字母 Z）。
  /// 其余字段（`y` `M` `d` `H` `m` `s` `S` `E` `D` `a` `k` `K` 等）intl 与
  /// SimpleDateFormat 一致，交给 intl 处理。
  ///
  /// **先解析成 token 再统一加引号**，而不是边扫边写：`'Z'Z` 这种「引号字面量
  /// 紧跟时区字段」的写法，边扫边写会得到 `'Z''+0000'`，其中的 `''` 被 intl
  /// 当成转义的单引号，解出 `Z'+0000`（JDK 是 `Z+0000`）。相邻字面量合并后
  /// 写成 `'Z+0000'` 才对。
  static String _substituteUnsupportedFields(
    String pattern,
    int offsetMillis,
    DateTime shifted,
    int firstDayOfWeek,
  ) {
    final tokens = <_Token>[];
    final literal = StringBuffer();

    void flushLiteral() {
      if (literal.isEmpty) return;
      tokens.add(_Literal(literal.toString()));
      literal.clear();
    }

    var inQuote = false;
    var i = 0;
    while (i < pattern.length) {
      final c = pattern[i];
      if (inQuote) {
        if (c == "'") {
          if (i + 1 < pattern.length && pattern[i + 1] == "'") {
            literal.write("'"); // '' -> 字面量单引号
            i += 2;
          } else {
            i += 1;
            inQuote = false;
          }
        } else {
          literal.write(c);
          i += 1;
        }
        continue;
      }
      if (c == "'") {
        if (i + 1 < pattern.length && pattern[i + 1] == "'") {
          literal.write("'");
          i += 2;
        } else {
          i += 1;
          inQuote = true;
        }
        continue;
      }
      if (c == 'Z' || c == 'z' || c == 'X') {
        var j = i;
        while (j < pattern.length && pattern[j] == c) {
          j += 1;
        }
        // 写进 literal 而不是立刻输出，好和相邻字面量合并成一段引号
        literal.write(_zoneText(c, j - i, offsetMillis));
        i = j;
        continue;
      }
      if (_weekFields.contains(c)) {
        var j = i;
        while (j < pattern.length && pattern[j] == c) {
          j += 1;
        }
        literal.write(
          _weekFieldText(c, j - i, shifted, firstDayOfWeek),
        );
        i = j;
        continue;
      }
      // 个数语义与 JDK 不同的字段：先数出连着几个，能自己算就替换成字面量，
      // 不能（比如 `HH` / `MMM` 本来就一致）就原样透传给 intl。
      if (_countSensitiveFields.contains(c)) {
        var j = i;
        while (j < pattern.length && pattern[j] == c) {
          j += 1;
        }
        final count = j - i;
        final text = _countSensitiveText(c, count, shifted);
        if (text != null) {
          literal.write(text);
        } else {
          // 这一段与 JDK 一致，交回 intl：逐字符写回 field
          for (var k = 0; k < count; k++) {
            flushLiteral();
            tokens.add(_Field(c));
          }
        }
        i = j;
        continue;
      }
      flushLiteral();
      tokens.add(_Field(c));
      i += 1;
    }
    flushLiteral();

    final out = StringBuffer();
    for (final t in tokens) {
      if (t is _Literal) {
        // 替换出来的文本可能含 `Z`（`X` 在偏移为 0 时输出字母 Z），必须包成字面量
        out.write("'${t.text.replaceAll("'", "''")}'");
      } else {
        out.write((t as _Field).char);
      }
    }
    return out.toString();
  }

  /// 时区字段的渲染规则（**JDK 25 实测**，不是从文档推的）
  ///
  /// - `Z`，1-5 个都一样：`+0800` / `-0330`；偏移为 0 是 `+0000`
  /// - `z`，1-3 个：`UTC`。这是因为 `SimpleTimeZone(sh, "UTC")` 的 ID 就是
  ///   "UTC" 且没有 display name，`getDisplayName(SHORT)` 直接返回 ID，
  ///   **与 Locale 无关**（en-US 与 zh-CN 实测都是 `UTC`）
  /// - `z`，4 个及以上：Locale 的长名（en-US 是 `Coordinated Universal Time`）。
  ///   这里固定取 en 的名，与 `_formatDate` 里「月份名 / 星期名走 en locale」
  ///   的既有约定一致
  /// - `X`：1 个 `+08`、2 个 `+0800`、3 个 `+08:00`，偏移为 0 时都是 `Z`；
  ///   4 个及以上 `SimpleDateFormat` 抛 `IllegalArgumentException`，这里同样抛
  static String _zoneText(String field, int count, int offsetMillis) {
    // JDK 只取到分钟，秒以下直接丢（实测 sh=28800 时 Z 是 +0000、X 是 +00）
    final totalMinutes = offsetMillis ~/ 60000;
    final sign = totalMinutes < 0 ? '-' : '+';
    final hh = _pad2(totalMinutes.abs() ~/ 60);
    final mm = _pad2(totalMinutes.abs() % 60);
    if (field == 'Z') return '$sign$hh$mm';
    if (field == 'z') {
      // 先判个数再判偏移：4 个以上与偏移无关
      return count >= 4 ? 'Coordinated Universal Time' : 'UTC';
    }
    // X：个数不合法要先抛，不能先走「偏移为 0 -> Z」的分支
    if (count >= 4) {
      throw FormatException(
        'SimpleDateFormat 不支持 $count 个 X（JDK 同样抛 IllegalArgumentException）',
      );
    }
    // 只有偏移**恰好**为 0 才输出字母 Z：实测 sh=28800（8 秒）时 JDK 给的是
    // `+00` / `+0000` / `+00:00`，不是 `Z`（Z 要整数毫秒为 0）
    if (offsetMillis == 0) return 'Z';
    return switch (count) {
      1 => '$sign$hh',
      2 => '$sign$hh$mm',
      _ => '$sign$hh:$mm',
    };
  }

  static String _pad2(int v) => v.toString().padLeft(2, '0');

  /// intl 不支持、需要自己算的周字段
  static const String _weekFields = 'wWFuY';

  /// **个数语义**与 JDK 不一致的字段（不是"intl 不支持"，是"同一串字符
  /// JDK 和 intl 解出来的结果不同"）
  ///
  /// JDK 25 实测（`Locale.US`，时刻 04:26:40.336）对 intl 实测：
  ///
  /// | pattern | JDK | intl | 处理 |
  /// | --- | --- | --- | --- |
  /// | `H` | `4` | `04` | 只有 **1 个**时不同，替换 |
  /// | `HH` | `04` | `04` | 一致，透传 |
  /// | `SSSS` | `0336` | `3360` | `S` 一律替换 |
  /// | `SSSSS` | `00336` | `33600` | 同上 |
  /// | `MMMMM` | `November` | `N` | **>= 5** 个时替换 |
  /// | `EEEEE` | `Saturday` | `S` | **>= 5** 个时替换 |
  ///
  /// 根因是两套规则：JDK 的数字字段是「**值按个数左补零、不截断**」，
  /// intl 的 `S` 是「小数秒**截断**到个数位」、`H` 强制补两位。
  /// 边界实测（毫秒 0 / 7 / 40 / 336）：JDK 的 `S` 是 `0 / 7 / 40 / 336`，
  /// intl 是 `000 / 007 / 040 / 336`。
  static const String _countSensitiveFields = 'SHME';

  /// 返回 null 表示「与 JDK 一致，交回 intl 处理」
  static String? _countSensitiveText(String field, int count, DateTime dt) {
    switch (field) {
      case 'S':
        // 毫秒值按个数左补零（JDK 不截断）
        return dt.millisecond.toString().padLeft(count, '0');
      case 'H':
        // 只有 1 个 H 时 JDK 不补零；2 个及以上与 intl 一致
        return count == 1 ? dt.hour.toString() : null;
      case 'M':
        // JDK 25 的 MMMMM 在 en_US 下给的是**全名**（不是窄名）
        return count >= 5 ? _enMonths[dt.month - 1] : null;
      case 'E':
        return count >= 5 ? _enWeekdays[dt.weekday - 1] : null;
      default:
        return null;
    }
  }

  /// en 月份全名（与 `_zoneText` 里「月份名/星期名走 en locale」的既有约定一致）
  static const List<String> _enMonths = <String>[
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  /// en 星期全名，按 [DateTime.weekday] 排列（1=周一 … 7=周日）
  static const List<String> _enWeekdays = <String>[
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  /// 周字段的渲染（算法是拿 JDK 25 的实测值反推并逐条验证的，不是从文档抄的）
  ///
  /// - `u`：周几编号，**1=周一 … 7=周日**，与 locale 无关。
  ///   Dart 的 [DateTime.weekday] 恰好就是这个编号，直接用。
  /// - `F`：这个月的第几个周几，`((day - 1) ~/ 7) + 1`，与 locale 无关。
  /// - `W`：月中的周。先算本月 1 号那周往前偏了几天
  ///   `offset = (dow(1号) - firstDayOfWeek + 7) % 7`，
  ///   再 `((day + offset - 1) ~/ 7) + 1`。
  /// - `w` / `Y`：年中的周与**周所属的年**（年界处可能与日历年不同）。
  ///   算法（对应 `GregorianCalendar`）：
  ///   `week1(y)` = 含 `y` 年 1 月 1 日的那周的开始日（minimalDays=1 时成立），
  ///   `woy = (今天 - week1(y)) / 7 + 1`，
  ///   `weeksIn(y) = (week1(y+1) - week1(y)) / 7`；
  ///   **`woy > weeksIn(y)` 时进位到下一年并把周数减去 `weeksIn(y)`**
  ///   ——实测 `2023-12-31`（en_US）是 `w=53, Y=2022` vs（zh）`w=1, Y=2023`，
  ///   正是这一步造成的差异。
  static String _weekFieldText(
    String field,
    int count,
    DateTime dt,
    int firstDayOfWeek,
  ) {
    final v = switch (field) {
      'u' => dt.weekday,
      'F' => ((dt.day - 1) ~/ 7) + 1,
      'W' => _weekOfMonth(dt, firstDayOfWeek),
      'w' => _weekOfYear(dt, firstDayOfWeek).$1,
      _ => _weekOfYear(dt, firstDayOfWeek).$2, // 'Y'
    };
    // 数字字段：个数表示最小位数，不足补零（与 SimpleDateFormat 一致）
    return v.toString().padLeft(count, '0');
  }

  /// Java 的周几编号：SUNDAY=1 … SATURDAY=7
  /// （[DateTime.weekday] 是 1=周一 … 7=周日，取个模换过来）
  static int _javaDow(DateTime dt) => dt.weekday % 7 + 1;

  /// 那一年第 1 周的开始日（minimalDaysInFirstWeek = 1）
  static DateTime _week1OfYear(int year, int firstDayOfWeek) {
    final jan1 = DateTime.utc(year, 1, 1);
    return jan1.subtract(
      Duration(days: (_javaDow(jan1) - firstDayOfWeek + 7) % 7),
    );
  }

  static int _weekOfMonth(DateTime dt, int firstDayOfWeek) {
    final first = DateTime.utc(dt.year, dt.month, 1);
    final offset = (_javaDow(first) - firstDayOfWeek + 7) % 7;
    return ((dt.day + offset - 1) ~/ 7) + 1;
  }

  /// 返回 `(周数, 周所属的年)`
  static (int, int) _weekOfYear(DateTime dt, int firstDayOfWeek) {
    final year = dt.year;
    final w1 = _week1OfYear(year, firstDayOfWeek);
    final days = dt.difference(w1).inDays;
    var woy = days ~/ 7 + 1;
    final weeksInYear =
        _week1OfYear(year + 1, firstDayOfWeek).difference(w1).inDays ~/ 7;
    if (woy > weeksInYear) {
      return (woy - weeksInYear, year + 1);
    }
    if (woy < 1) {
      return (_week1OfYear(year, firstDayOfWeek)
                  .difference(_week1OfYear(year - 1, firstDayOfWeek))
                  .inDays ~/
              7,
          year - 1);
    }
    return (woy, year);
  }
}

/// pattern 的一段：字面量或字段
sealed class _Token {
  const _Token();
}

final class _Literal extends _Token {
  final String text;

  const _Literal(this.text);
}

final class _Field extends _Token {
  /// 单个字段字符（连续同字符会拆成多个 [_Field]，重新拼回去与原 pattern 一致）
  final String char;

  const _Field(this.char);
}
