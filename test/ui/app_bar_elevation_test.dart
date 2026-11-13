import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/constants/event_bus.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/ui/theme_adapter.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// AppBar 底部阴影必须跟原项目 TitleBar.kt 的 `elevation = context.elevation`
/// 一致：默认 4dp、EInk 模式 0、并跟随「界面设置 - 工具栏阴影」。
///
/// 之前 AppBarTheme 把 elevation 写死成 0，导致：
/// - 列表首项那 36dp 设计留白变成一整块纯背景色，看着像突兀间隔；
/// - 界面设置里的阴影值对绝大多数页面无效。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppConfig.instance.init();
  });

  test('默认阴影为 4dp，滚动前后一致', () {
    for (final theme in [ThemeAdapter.lightTheme, ThemeAdapter.darkTheme]) {
      expect(theme.appBarTheme.elevation, 4.0);
      // 原项目 TitleBar 设了 stateListAnimator = null，阴影恒定，
      // 不能出现「一滚动阴影就消失」的情况。
      expect(theme.appBarTheme.scrolledUnderElevation, 4.0);
    }
  });

  test('阴影值跟随界面设置', () {
    AppConfig.instance.elevation = 0;
    expect(ThemeAdapter.lightTheme.appBarTheme.elevation, 0.0);
    expect(ThemeAdapter.lightTheme.appBarTheme.scrolledUnderElevation, 0.0);

    AppConfig.instance.elevation = 8;
    expect(ThemeAdapter.lightTheme.appBarTheme.elevation, 8.0);
    expect(ThemeAdapter.lightTheme.appBarTheme.scrolledUnderElevation, 8.0);
  });

  test('背景色不因滚动被 surfaceTint 改变', () {
    for (final theme in [ThemeAdapter.lightTheme, ThemeAdapter.darkTheme]) {
      expect(theme.appBarTheme.surfaceTintColor, Colors.transparent);
    }
  });

  testWidgets('AppBar 内部 Material 真的拿到 elevation（阴影会绘制）', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeAdapter.lightTheme,
        home: Scaffold(
          appBar: AppBar(title: const Text('t')),
          body: const SizedBox.expand(),
        ),
      ),
    );
    final materials = tester.widgetList<Material>(
      find.descendant(of: find.byType(AppBar), matching: find.byType(Material)),
    );
    expect(materials, isNotEmpty);
    expect(materials.any((m) => m.elevation >= 4.0), isTrue);
  });

  testWidgets('设为 0 时阴影消失', (tester) async {
    AppConfig.instance.elevation = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeAdapter.lightTheme,
        home: Scaffold(
          appBar: AppBar(title: const Text('t')),
          body: const SizedBox.expand(),
        ),
      ),
    );
    final materials = tester.widgetList<Material>(
      find.descendant(of: find.byType(AppBar), matching: find.byType(Material)),
    );
    expect(materials.every((m) => m.elevation == 0.0), isTrue);
  });

  test('RECREATE 事件可订阅，触发后主题重新求值', () async {
    // LegavaApp 订阅 RECREATE 后 setState 重建 MaterialApp.router，
    // 这里锁住链路两端：事件能到达 + ThemeAdapter getter 能读到新值。
    // （LegavaApp 依赖完整 appRouter/DB 初始化，无法在 widget test 里 pump）
    var fired = 0;
    final cancel = observeEvent(EventBus.recreate, (_) => fired++);
    addTearDown(cancel);

    AppConfig.instance.elevation = 12;
    postEvent(EventBus.recreate, '');
    await Future<void>.delayed(Duration.zero);

    expect(fired, 1);
    expect(ThemeAdapter.lightTheme.appBarTheme.elevation, 12.0);
  });
}
