import 'package:flutter_test/flutter_test.dart';
import 'package:legava/utils/read_duration_format.dart';

void main() {
  ReadDurationLabels labels() => ReadDurationLabels(
    days: (n) => '$n天',
    hours: (n) => '$n小时',
    minutes: (n) => '$n分钟',
    seconds: (n) => '$n秒',
    zero: '0秒',
  );

  String fmt(int ms, {bool useDays = false, bool showSeconds = true}) =>
      formatReadDuration(
        ms,
        useDays: useDays,
        showSeconds: showSeconds,
        labels: labels(),
      );

  test('毫秒单位：1 小时显示为 1小时 而不是 1000小时', () {
    expect(fmt(3600000), '1小时');
    expect(fmt(60000), '1分钟');
    expect(fmt(1000), '1秒');
  });

  test('组合时长', () {
    // 1天2小时3分钟4秒
    expect(
      fmt(((1 * 24 + 2) * 60 + 3) * 60000 + 4000, useDays: true),
      '1天2小时3分钟4秒',
    );
    // useDays=false 时 26 小时直接显示 26小时
    expect(fmt(26 * 3600000), '26小时');
  });

  test('showSeconds=false 且达小时级时省略秒', () {
    expect(fmt(3600000 + 5000, showSeconds: false), '1小时');
    expect(fmt(65000, showSeconds: false), '1分钟5秒');
  });

  test('零与负值', () {
    expect(fmt(0), '0秒');
    expect(fmt(-1), '0秒');
  });
}
