import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/config/app_config.dart';

/// 底部栏高度模式（本端增强）
void main() {
  group('AppConfig.resolveBottomBarHeight', () {
    test('自动：iOS 49（原生 tab bar），其他平台 56', () {
      expect(AppConfig.resolveBottomBarHeight(0, isIOS: true), 49);
      expect(AppConfig.resolveBottomBarHeight(0, isIOS: false), 56);
    });

    test('紧凑 48', () {
      expect(AppConfig.resolveBottomBarHeight(1, isIOS: true), 48);
      expect(AppConfig.resolveBottomBarHeight(1, isIOS: false), 48);
    });

    test('标准 56', () {
      expect(AppConfig.resolveBottomBarHeight(2, isIOS: true), 56);
      expect(AppConfig.resolveBottomBarHeight(2, isIOS: false), 56);
    });

    test('舒适 64', () {
      expect(AppConfig.resolveBottomBarHeight(3, isIOS: true), 64);
      expect(AppConfig.resolveBottomBarHeight(3, isIOS: false), 64);
    });

    test('未知取值回退到自动', () {
      expect(AppConfig.resolveBottomBarHeight(99, isIOS: true), 49);
      expect(AppConfig.resolveBottomBarHeight(-1, isIOS: false), 56);
    });
  });

  test('iOS 底部栏背景延伸到底、内容避开安全区', _safeAreaGuard);
}

/// iOS 底部栏必须让 SafeArea 包住 DecoratedBox，使 Home Indicator
/// 安全区也覆盖栏背景色；否则底部 34pt 露出底层形成断层。

/// iOS 底部栏必须让 SafeArea 包住 DecoratedBox，使 Home Indicator
/// 安全区也覆盖栏背景色；否则底部 34pt 露出底层形成断层。
void _safeAreaGuard() {
  const path = 'lib/ui/main/main_activity.dart';
  final src = File(path).readAsStringSync();
  final outerSized = src.indexOf('return SizedBox(');
  final decorated = src.indexOf('child: DecoratedBox(', outerSized);
  final innerSafeArea = src.indexOf('child: SafeArea(', decorated);
  expect(outerSized, greaterThan(0));
  expect(decorated, greaterThan(outerSized));
  expect(innerSafeArea, greaterThan(decorated));
  // 外层定总高（背景延伸到底），内层 SafeArea 只约束内容
  expect(src.contains('height: barHeight'), isTrue);
  expect(
    src.substring(outerSized, innerSafeArea).contains('SafeArea('),
    isFalse,
  );
}
