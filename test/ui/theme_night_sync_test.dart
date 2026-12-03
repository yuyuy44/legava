// 系统夜间模式同步回归
//
// 两套 ThemeData 同时构建，accent 若用动态 getter 会把「当前亮度」的色
// 固化进另一套主题；且全局缺亮度监听时切系统夜间不会重建 MaterialApp。
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ThemeAdapter 两套主题用各自的固定强调色', () {
    final src = File('lib/ui/theme_adapter.dart').readAsStringSync();
    expect(src.contains('config.colorAccent)'), isTrue);
    expect(src.contains('config.colorAccentNight)'), isTrue);
    // 不能两套都调动态 getter
    expect(src.contains('accentColor: Color(ThemeConfig.getAccentColor())'), isFalse);
  });

  test('LegavaApp 监听系统亮度变化并重建', () {
    final src = File('lib/legava_app.dart').readAsStringSync();
    expect(src.contains('WidgetsBindingObserver'), isTrue);
    expect(src.contains('didChangePlatformBrightness'), isTrue);
    expect(src.contains('ThemeAdapter.themeMode == ThemeMode.system'), isTrue);
  });

  test('听书页时间文字不写死白色', () {
    final src = File(
      'lib/ui/book/audio/audio_play_activity.dart',
    ).readAsStringSync();
    expect(src.contains("style: const TextStyle(\n                                            color: Colors.white,"), isFalse);
  });
}
