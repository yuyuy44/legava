import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/ui/theme_adapter.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// AppBar 内嵌搜索框的文字颜色必须跟 AppBar 前景色一致
///
/// 背景：AppBar 背景是 `primaryColor`（浅色主题默认 #795548 深棕），
/// 而 `TextField` 的默认输入样式取自 `textTheme.bodyLarge` —— 那是按
/// **页面背景**（surface，浅色）取色的深色文字，压在深色的 AppBar 上
/// 完全看不清（这正是「文件管理 / 阅读记录顶部搜索框看不清」的原因）。
///
/// 修法：显式用 `appBarTheme.foregroundColor`（由 primaryColor 亮度推导）。
/// explore_page / toc_activity / settings_search_page 早已这样写，
/// 本次补齐 file_manage / read_record / remote_book / bookshelf_manage。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppConfig.instance.init();
  });

  /// WCAG 相对亮度
  double luminance(Color color) {
    double channel(double v) {
      final c = v / 255;
      return c <= 0.03928
          ? c / 12.92
          : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
    }

    return 0.2126 * channel(color.r * 255) +
        0.7152 * channel(color.g * 255) +
        0.0722 * channel(color.b * 255);
  }

  double contrast(Color a, Color b) {
    final la = luminance(a);
    final lb = luminance(b);
    final lighter = la > lb ? la : lb;
    final darker = la > lb ? lb : la;
    return (lighter + 0.05) / (darker + 0.05);
  }

  /// 渲染一个「AppBar 内嵌搜索框」，颜色取自 AppBar 前景色
  Future<({Color input, Color? hint, Color bg})> probe(
    WidgetTester tester,
    ThemeMode mode,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeAdapter.lightTheme,
        darkTheme: ThemeAdapter.darkTheme,
        themeMode: mode,
        home: Scaffold(
          appBar: AppBar(
            title: SizedBox(
              height: 30,
              child: Builder(
                builder: (context) {
                  final fg = Theme.of(context).appBarTheme.foregroundColor;
                  return TextField(
                    style: TextStyle(fontSize: 14, color: fg),
                    decoration: InputDecoration(
                      hintText: '搜索',
                      hintStyle: TextStyle(
                        fontSize: 14,
                        color: fg?.withValues(alpha: 0.7),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );

    final theme = Theme.of(tester.element(find.byType(EditableText)));
    final editable = tester.widget<EditableText>(find.byType(EditableText));
    final hintFinder = find.text('搜索');
    return (
      input: editable.style.color!,
      hint: hintFinder.evaluate().isNotEmpty
          ? tester.widget<Text>(hintFinder).style?.color
          : null,
      bg: theme.appBarTheme.backgroundColor ?? theme.colorScheme.surface,
    );
  }

  testWidgets('浅色主题：搜索框文字对比度达标（旧写法不达标）', (tester) async {
    final light = await probe(tester, ThemeMode.light);

    // 修复后：文字 = AppBar 前景色，对比度达到 WCAG AA（4.5:1）
    expect(contrast(light.input, light.bg), greaterThanOrEqualTo(4.5));

    // 旧写法（沿用 textTheme.bodyLarge）在同一背景上不合格 —— 锁住回归
    final oldColor = ThemeAdapter.lightTheme.textTheme.bodyLarge!.color!;
    expect(
      contrast(oldColor, light.bg),
      lessThan(4.5),
      reason: '正文色压在 AppBar 背景上对比度不足，正是本次修复的问题',
    );
  });

  testWidgets('深色主题：搜索框文字 = AppBar 前景色且对比度达标', (tester) async {
    final dark = await probe(tester, ThemeMode.dark);
    expect(dark.input, ThemeAdapter.darkTheme.appBarTheme.foregroundColor);
    expect(contrast(dark.input, dark.bg), greaterThanOrEqualTo(4.5));
  });
}
