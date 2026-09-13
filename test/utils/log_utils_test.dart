import 'package:flutter_test/flutter_test.dart';

import 'package:legava_flutter/utils/log_utils.dart';

void main() {
  group('LogUtils.formatLogTime', () {
    test('按 yy-MM-dd HH:mm:ss.SSS 格式输出', () {
      final dateTime = DateTime(2024, 1, 2, 3, 4, 5, 678);
      expect(LogUtils.formatLogTime(dateTime), '24-01-02 03:04:05.678');
    });

    test('个位数月份/日期/时分会补零', () {
      final dateTime = DateTime(2025, 9, 8, 7, 6, 5, 40);
      final formatted = LogUtils.formatLogTime(dateTime);
      expect(formatted, '25-09-08 07:06:05.040');
    });

    test('保留常量格式与保留天数', () {
      expect(LogUtils.timePattern, 'yy-MM-dd HH:mm:ss.SSS');
      expect(LogUtils.logRetentionDays, 7);
    });
  });
}
