/// `java.text.SimpleDateFormat` 格式化测试
///
/// 书源 API `java.timeFormatUTC(time, format, sh)` 在原项目里是
/// `SimpleDateFormat(format, Locale.getDefault())` +
/// `setTimeZone(SimpleTimeZone(sh, "UTC"))`。legava 用 intl 的 `DateFormat`
/// 顶替，但 intl 有两个坑（详见 `legava_architecture_review.md` 待办 35）：
///
/// 1. `sh` 是**毫秒**偏移，不是小时
/// 2. intl 对 `Z` / `z` / `X` 一律输出空串，得自己补
///
/// 期望值全部按 JDK 25 实测（定向 1848 组 + 随机 8000 组 + 真实 pattern 252 组
/// 对拍，时区部分 0 差异），不是从文档推的。
library;

import 'package:test/test.dart';
import 'package:legava/utils/java_date_format.dart';

void main() {
  // 2025-11-01T12:26:40.000Z
  const t = 1762000000000;

  group('sh 是毫秒偏移，不是小时', () {
    test('整小时时区', () {
      expect(
        JavaDateFormat.formatWithOffset(t, 'yyyy-MM-dd HH:mm:ss', 0),
        '2025-11-01 12:26:40',
      );
      expect(
        JavaDateFormat.formatWithOffset(t, 'yyyy-MM-dd HH:mm:ss', 28800000),
        '2025-11-01 20:26:40',
      );
      expect(
        JavaDateFormat.formatWithOffset(t, 'yyyy-MM-dd HH:mm:ss', -18000000),
        '2025-11-01 07:26:40',
      );
    });

    test('半小时 / 45 分钟时区不再被砍成整小时', () {
      // +05:30 印度：旧实现 `sh ~/ 3600000` 会算成 +5
      expect(
        JavaDateFormat.formatWithOffset(t, 'yyyy-MM-dd HH:mm:ss', 19800000),
        '2025-11-01 17:56:40',
      );
      // +05:45 尼泊尔
      expect(JavaDateFormat.formatWithOffset(t, 'HH:mm', 20700000), '18:11');
      // -03:30 纽芬兰
      expect(
        JavaDateFormat.formatWithOffset(t, 'yyyy-MM-dd HH:mm', -12600000),
        '2025-11-01 08:56',
      );
    });
  });

  group('时区字段（intl 输出空串，必须自己补）', () {
    test('Z / ZZZZ 是 RFC822 偏移，与个数无关', () {
      expect(
        JavaDateFormat.formatWithOffset(t, 'yyyy-MM-dd HH:mm:ss Z', 28800000),
        '2025-11-01 20:26:40 +0800',
      );
      expect(
        JavaDateFormat.formatWithOffset(
          t,
          'yyyy-MM-dd HH:mm:ss ZZZZ',
          28800000,
        ),
        '2025-11-01 20:26:40 +0800',
      );
      expect(
        JavaDateFormat.formatWithOffset(t, 'yyyy-MM-dd HH:mm:ss Z', 19800000),
        '2025-11-01 17:56:40 +0530',
      );
      expect(
        JavaDateFormat.formatWithOffset(t, 'yyyy-MM-dd HH:mm:ss Z', 0),
        '2025-11-01 12:26:40 +0000',
      );
    });

    test('z 是常量 UTC（SimpleTimeZone 的 ID 就叫 UTC，与 Locale 无关）', () {
      for (final sh in [0, 28800000, 19800000, -12600000]) {
        expect(
          JavaDateFormat.formatWithOffset(t, 'yyyy-MM-dd z', sh),
          '2025-11-01 UTC',
          reason: 'sh=$sh',
        );
      }
    });

    test('zzzz 是 Locale 长名（en，与月份名/星期名走 en 的既有约定一致）', () {
      expect(
        JavaDateFormat.formatWithOffset(
          t,
          'yyyy-MM-dd HH:mm:ss zzzz',
          28800000,
        ),
        '2025-11-01 20:26:40 Coordinated Universal Time',
      );
    });

    test('X 按个数输出，偏移为 0 时是字母 Z', () {
      expect(
        JavaDateFormat.formatWithOffset(t, "yyyy-MM-dd'T'HH:mm:ssX", 28800000),
        '2025-11-01T20:26:40+08',
      );
      expect(
        JavaDateFormat.formatWithOffset(t, "yyyy-MM-dd'T'HH:mm:ssXX", 28800000),
        '2025-11-01T20:26:40+0800',
      );
      expect(
        JavaDateFormat.formatWithOffset(t, 'yyyy-MM-dd HH:mm:ssXXX', 19800000),
        '2025-11-01 17:56:40+05:30',
      );
      expect(
        JavaDateFormat.formatWithOffset(t, 'yyyy-MM-dd HH:mm:ssXXX', 0),
        '2025-11-01 12:26:40Z',
      );
    });

    test('只有偏移恰好为 0 才是 Z（8 秒偏移 JDK 给 +00 不是 Z）', () {
      expect(JavaDateFormat.formatWithOffset(t, 'X', 28800), '+00');
      expect(JavaDateFormat.formatWithOffset(t, 'XXX', 28800), '+00:00');
      expect(JavaDateFormat.formatWithOffset(t, 'Z', 28800), '+0000');
    });

    test('4 个及以上 X 抛异常（JDK 同样抛 IllegalArgumentException）', () {
      expect(
        () => JavaDateFormat.formatWithOffset(t, 'yyyy XXXX', 28800000),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('单引号字面量不能被当成字段', () {
    test("'Z' 是字母 Z", () {
      expect(JavaDateFormat.formatWithOffset(t, "'Z'", 28800000), 'Z');
      expect(
        JavaDateFormat.formatWithOffset(t, "yyyy'Z'Z", 28800000),
        '2025Z+0800',
      );
      expect(JavaDateFormat.formatWithOffset(t, "'Z'Z", 0), 'Z+0000');
    });

    test("官方默认书源 httpTTS.json 用的 'Z' 字面量", () {
      expect(
        JavaDateFormat.formatWithOffset(t, "yyyy-MM-dd'T'HH:mm:ss'Z'", 0),
        '2025-11-01T12:26:40Z',
      );
      expect(
        JavaDateFormat.formatWithOffset(
          t,
          "yyyy-MM-dd'T'HH:mm:ss'Z'",
          28800000,
        ),
        '2025-11-01T20:26:40Z',
      );
    });

    test('HH:mm 里的冒号不受影响', () {
      expect(JavaDateFormat.formatWithOffset(t, "HH'Z'mm", 28800000), '20Z26');
    });
  });

  group('常见 pattern 与 JDK 一致', () {
    test('一批真实书源写法', () {
      expect(
        JavaDateFormat.formatWithOffset(t, 'yyyyMMddHHmmss', 0),
        '20251101122640',
      );
      expect(
        JavaDateFormat.formatWithOffset(t, 'yyyyMMddHHmmss', 28800000),
        '20251101202640',
      );
      expect(
        JavaDateFormat.formatWithOffset(t, 'yyyyMMddHHmmss', 19800000),
        '20251101175640',
      );
      expect(
        JavaDateFormat.formatWithOffset(t, 'yyyy年MM月dd日 HH:mm', 0),
        '2025年11月01日 12:26',
      );
      expect(
        JavaDateFormat.formatWithOffset(t, 'yyyy年MM月dd日 HH:mm', 28800000),
        '2025年11月01日 20:26',
      );
      expect(
        JavaDateFormat.formatWithOffset(t, 'yyyy年MM月dd日 HH:mm', 19800000),
        '2025年11月01日 17:56',
      );
      expect(
        JavaDateFormat.formatWithOffset(t, 'yyyy/MM/dd', 28800000),
        '2025/11/01',
      );
      expect(
        JavaDateFormat.formatWithOffset(
          t,
          'EEE, dd MMM yyyy HH:mm:ss Z',
          28800000,
        ),
        'Sat, 01 Nov 2025 20:26:40 +0800',
      );
    });
  });

  group('时间戳边界', () {
    test('0 与负数时间戳', () {
      expect(
        JavaDateFormat.formatWithOffset(0, 'yyyy-MM-dd HH:mm:ss', 0),
        '1970-01-01 00:00:00',
      );
      expect(
        JavaDateFormat.formatWithOffset(-1000, 'yyyy-MM-dd HH:mm:ss', 0),
        '1969-12-31 23:59:59',
      );
      expect(
        JavaDateFormat.formatWithOffset(-1000, 'yyyy-MM-dd HH:mm:ss', 28800000),
        '1970-01-01 07:59:59',
      );
    });
  });

  // ==================== 周字段（intl 不支持，必须自己算）====================
  //
  // 期望值全部来自 **JDK 25 实测**（本机 javac/java 跑 SimpleDateFormat，
  // Locale.US 与 Locale.CHINA 各一份），不是从文档推的。
  // 关键差异：zh_CN 的 firstDayOfWeek 是 2（周一），en_US 是 1（周日），
  // 两者的 minimalDaysInFirstWeek 都是 1。

  group('周字段（JDK 25 实测值）', () {
    const sh = 28800000; // UTC+8，与实测机的默认时区一致

    int field(String pattern, int ts, int fdow) => int.parse(
          JavaDateFormat.formatWithOffset(
            ts,
            pattern,
            sh,
            firstDayOfWeek: fdow,
          ),
        );

    // [ts, u, F, W, w, Y]
    const us = <List<int>>[
      [0, 4, 1, 1, 1, 1970],
      [1700000000000, 3, 3, 3, 46, 2023],
      [1740000000000, 4, 3, 4, 8, 2025],
      [1703980800000, 7, 5, 6, 1, 2024],
      [1672444800000, 6, 5, 5, 53, 2022],
      [1577606400000, 7, 5, 5, 1, 2020],
    ];
    const zh = <List<int>>[
      [1700000000000, 3, 3, 3, 47, 2023],
      [1703980800000, 7, 5, 5, 53, 2023],
      [1672444800000, 6, 5, 5, 1, 2023],
      [1577606400000, 7, 5, 5, 52, 2019],
      [1735603200000, 2, 5, 6, 1, 2025],
    ];

    test('u / F 与 locale 无关', () {
      for (final row in us) {
        expect(field('u', row[0], 1), row[1]);
        expect(field('u', row[0], 2), row[1]);
        expect(field('F', row[0], 1), row[2]);
        expect(field('F', row[0], 2), row[2]);
      }
    });

    test('W / w / Y —— en_US（firstDayOfWeek=1）', () {
      for (final row in us) {
        expect(field('W', row[0], 1), row[3]);
        expect(field('w', row[0], 1), row[4]);
        expect(field('Y', row[0], 1), row[5]);
      }
    });

    test('W / w / Y —— zh_CN（firstDayOfWeek=2）', () {
      for (final row in zh) {
        expect(field('W', row[0], 2), row[3]);
        expect(field('w', row[0], 2), row[4]);
        expect(field('Y', row[0], 2), row[5]);
      }
    });

    test('年界：w 溢出时 Y 进位到明年（两边差一周）', () {
      // 2022-12-31：en_US 是 2022 年第 53 周，zh_CN 已经是 2023 年第 1 周
      expect(field('Y', 1672444800000, 1), 2022);
      expect(field('w', 1672444800000, 1), 53);
      expect(field('Y', 1672444800000, 2), 2023);
      expect(field('w', 1672444800000, 2), 1);
    });

    test('不再是字母原样输出，且引号里的仍是字面量', () {
      expect(
        JavaDateFormat.formatWithOffset(1740000000000, 'yyyy-MM-dd-w', sh),
        '2025-02-20-8',
      );
      expect(JavaDateFormat.formatWithOffset(1740000000000, 'ww', sh), '08');
      expect(JavaDateFormat.formatWithOffset(1740000000000, "'w'", sh), 'w');
    });
  });

  // ==================== 字段「个数」语义 ====================
  //
  // 期望值同样来自 **JDK 25 实测**（Locale.US，时刻 04:26:40.336）。
  // 两套规则的根因：JDK 的数字字段是「**值按个数左补零、不截断**」，
  // intl 的 `S` 是「小数秒截断到个数位」、`H` 强制补两位。

  group('字段个数语义（JDK 25 实测值）', () {
    const ts = 1761971200000 + 336; // 2025-11-01 04:26:40.336 UTC

    String fmt(String pattern) =>
        JavaDateFormat.formatWithOffset(ts, pattern, 0);

    test('S：毫秒值按个数左补零（intl 是截断小数秒）', () {
      expect(fmt('S'), '336');
      expect(fmt('SS'), '336');
      expect(fmt('SSS'), '336');
      expect(fmt('SSSS'), '0336'); // intl 会给 3360
      expect(fmt('SSSSS'), '00336'); // intl 会给 33600
    });

    test('S 的毫秒边界（JDK 不补零到 3 位）', () {
      for (final ms in <int>[0, 7, 40, 336]) {
        final base = 1761971200000 + ms;
        expect(
          JavaDateFormat.formatWithOffset(base, 'S', 0),
          ms.toString(),
        );
        expect(
          JavaDateFormat.formatWithOffset(base, 'SS', 0),
          ms.toString().padLeft(2, '0'),
        );
        expect(
          JavaDateFormat.formatWithOffset(base, 'SSSS', 0),
          ms.toString().padLeft(4, '0'),
        );
      }
    });

    test('H：只有 1 个时不补零（intl 一律补两位）', () {
      expect(fmt('H'), '4'); // intl 会给 04
      expect(fmt('HH'), '04'); // 一致，透传
    });

    test('M / E：5 个及以上 JDK 给全名（intl 给首字母）', () {
      expect(fmt('MMMMM'), 'November'); // intl 给 N
      expect(fmt('EEEEE'), 'Saturday'); // intl 给 S
      // 小于等于 4 个两边一致
      expect(fmt('MMM'), 'Nov');
      expect(fmt('MMMM'), 'November');
      expect(fmt('EEE'), 'Sat');
      expect(fmt('EEEE'), 'Saturday');
    });

    test('引号里的同名字母仍是字面量', () {
      expect(fmt("'H'"), 'H');
      expect(fmt("'MMMMM'"), 'MMMMM');
      expect(fmt("HH'H'"), '04H');
    });
  });
}
