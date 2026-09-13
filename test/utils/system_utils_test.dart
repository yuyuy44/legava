import 'package:flutter_test/flutter_test.dart';

import 'package:legava_flutter/utils/system_utils.dart';

void main() {
  group('SystemUtils', () {
    test('platformName 返回已知平台名', () {
      final name = SystemUtils.platformName;
      expect(name, isNotEmpty);
      expect(
        ['Web', 'Windows', 'macOS', 'Linux', 'Android', 'iOS', 'Unknown'],
        contains(name),
      );
    });

    test('isMobile 与平台名判断一致', () {
      final name = SystemUtils.platformName;
      final expected = name == 'Android' || name == 'iOS';
      expect(SystemUtils.isMobile, expected);
    });

    test('未初始化时 androidSdkInt 为 null', () {
      // 非 Android 平台上 initAndroidSdkInt 会直接返回，不会设置该值
      expect(SystemUtils.androidSdkInt, isNull);
    });

    test('isAndroid8 在 SDK 版本未知时为 false', () {
      // 该判断要求 sdkInt 落在 26..27，未知时不应为 true
      expect(SystemUtils.isAndroid8, isFalse);
    });
  });
}
