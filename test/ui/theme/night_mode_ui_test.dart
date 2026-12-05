// 夜间模式 UI：toast 拿 App context + 底栏用亮色分隔
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('toast 传 App 内 context 以适配夜间主题', () {
    final src = File('lib/utils/app_toast.dart').readAsStringSync();
    expect(src.contains('context: appNavigatorKey.currentContext'), isTrue);
  });

  test('底栏阴影在暗色主题用亮色分隔', () {
    final src = File('lib/ui/main/main_activity.dart').readAsStringSync();
    expect(src.contains('Theme.of(context).brightness == Brightness.dark'), isTrue);
    expect(src.contains('Colors.white.withValues(alpha: 0.16)'), isTrue);
  });
}
