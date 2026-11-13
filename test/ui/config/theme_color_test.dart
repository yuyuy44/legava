import 'package:material_ui/material_ui.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/ui/config/theme_color.dart';
import 'package:legava/ui/config/theme_config_fragment.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 主题自定义颜色：日/夜间 × 4 个目标必须写到各自的键上。
///
/// 回归背景：旧实现用 (isPrimary, isBackground) 两个 bool 表达 4 个入口，
/// 只有 3 个分支，「强调色」和「主色调」都落到 colorPrimary，
/// colorAccent / colorAccentNight 永远改不了。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppConfig.instance.init();
  });

  const int marker = 0xFF123456;

  test('8 种组合各写各的键，互不串写', () {
    for (final isNight in [false, true]) {
      for (final target in ThemeColorTarget.values) {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        // getter/setter 直接读写同一份 prefs，逐项验证
        final before = <ThemeColorTarget, int>{
          for (final t in ThemeColorTarget.values)
            t: readThemeColor(t, isNight: isNight),
        };

        saveThemeColor(target, isNight: isNight, value: marker);

        expect(readThemeColor(target, isNight: isNight), marker);
        for (final other in ThemeColorTarget.values) {
          if (other == target) continue;
          expect(
            readThemeColor(other, isNight: isNight),
            before[other],
            reason: '$target 不能改写 $other',
          );
        }
      }
    }
  });

  test('夜间/日间两套颜色互不干扰', () {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    saveThemeColor(ThemeColorTarget.accent, isNight: false, value: marker);
    expect(
      readThemeColor(ThemeColorTarget.accent, isNight: true),
      isNot(marker),
    );
  });

  test('标题 key 覆盖 4 个目标 × 日/夜', () {
    for (final target in ThemeColorTarget.values) {
      final day = themeColorTitleKey(target, isNight: false);
      final night = themeColorTitleKey(target, isNight: true);
      expect(day, isNot(night));
      expect(day, isNotEmpty);
    }
    expect(
      themeColorTitleKey(ThemeColorTarget.accent, isNight: false),
      'day_accent_color',
    );
    expect(
      themeColorTitleKey(ThemeColorTarget.accent, isNight: true),
      'night_accent_color',
    );
  });

  for (final isNight in [false, true]) {
    testWidgets('点击${isNight ? '夜间' : '日间'}强调色，写入 colorAccent 而非主色调', (
      tester,
    ) async {
      final primaryBefore = isNight
          ? AppConfig.instance.colorPrimaryNight
          : AppConfig.instance.colorPrimary;

      // 主题页是长 ListView，默认 600 高的测试视口不会构建靠后的条目。
      // 放大视口让全部 ListTile 进入树中，避免懒加载导致找不到 key。
      tester.view.physicalSize = const Size(1200, 4000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: Scaffold(body: ThemeConfigFragment())),
        ),
      );
      await tester.pumpAndSettle();

      final item = find.byKey(
        ValueKey(
          isNight ? 'theme_color_accent_night' : 'theme_color_accent_day',
        ),
      );
      expect(item, findsOneWidget);
      await tester.tap(item);
      await tester.pumpAndSettle();

      expect(find.byType(ColorPicker), findsOneWidget);
      // 直接调用选择器的回调模拟选色，避免依赖具体调色板交互
      tester
          .widget<ColorPicker>(find.byType(ColorPicker))
          .onColorChanged(const Color(marker));
      await tester.pump();

      await tester.tap(find.byType(TextButton).last);
      await tester.pumpAndSettle();

      if (isNight) {
        expect(AppConfig.instance.colorAccentNight, marker);
        expect(AppConfig.instance.colorPrimaryNight, primaryBefore);
      } else {
        expect(AppConfig.instance.colorAccent, marker);
        expect(AppConfig.instance.colorPrimary, primaryBefore);
      }
    });
  }
}
