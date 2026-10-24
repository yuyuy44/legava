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
}
