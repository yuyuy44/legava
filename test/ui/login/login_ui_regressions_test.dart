import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/ui/login/source_login_dialog.dart';
import 'package:legava/ui/login/source_login_view_model.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/ui/theme_adapter.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 登录页三个回归点的护栏：
/// 1. AppBar 上的「更多菜单」按钮颜色（全局 popupMenuTheme.iconColor 会盖掉
///    AppBar 的 actionsIconTheme，之前反复出问题就栽在这）；
/// 2. `loginUi` 是空壳（[] / {} / null）时不应被当成「有表单」，
///    否则有登录地址的源会显示「无登录配置」；
/// 3. 旧版登录对话框里 `Flexible` 被 `Padding` 包住会抛
///    "Incorrect use of ParentDataWidget"（整页崩溃）。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // ThemeAdapter 依赖 AppConfig（读取主题色），必须先初始化
  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppConfig.instance.init();
  });

  const key = 'https://example.com';
  const type = 'bookSource';

  group('AppBar 菜单按钮颜色', () {
    test('全局 popupMenuTheme 不得设置 iconColor', () {
      // 一旦设置，PopupMenuButton 取色为
      //   widget.iconColor ?? popupMenuTheme.iconColor ?? IconTheme.color
      // 会盖掉 AppBar 的 actionsIconTheme，导致 AppBar 上的菜单按钮颜色不对。
      expect(ThemeAdapter.lightTheme.popupMenuTheme.iconColor, isNull);
      expect(ThemeAdapter.darkTheme.popupMenuTheme.iconColor, isNull);
    });

    testWidgets('AppBar 内的 PopupMenuButton 使用 AppBar 前景色', (tester) async {
      final theme = ThemeAdapter.lightTheme;
      final foreground = theme.appBarTheme.foregroundColor;

      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            appBar: AppBar(
              title: const Text('t'),
              actions: [
                PopupMenuButton<String>(
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'a', child: Text('a')),
                  ],
                ),
              ],
            ),
          ),
        ),
      );

      // PopupMenuButton 内部就是一个 IconButton
      final button = tester.widget<IconButton>(
        find.descendant(
          of: find.byType(PopupMenuButton<String>),
          matching: find.byType(IconButton),
        ),
      );
      expect(button.color, foreground);
    });
  });

  group('hasLoginForm 判定（空壳不算表单）', () {
    BookSource sourceWith(String? loginUi) =>
        BookSource(bookSourceUrl: key, bookSourceName: 's')..loginUi = loginUi;

    test('空 / [] / {} / null 都视为没有表单', () {
      expect(sourceWith(null).hasLoginForm(), isFalse);
      expect(sourceWith('').hasLoginForm(), isFalse);
      expect(sourceWith('[]').hasLoginForm(), isFalse);
      expect(sourceWith(' [ ] ').hasLoginForm(), isFalse);
      expect(sourceWith('{}').hasLoginForm(), isFalse);
      expect(sourceWith('null').hasLoginForm(), isFalse);
    });

    test('有实际行时才算有表单', () {
      final source = sourceWith(
        '[{"type":"button","name":"登录","action":"登录"}]',
      );
      expect(source.hasLoginForm(), isTrue);
    });

    test('v2 格式（version:2）视为有表单', () {
      final source = sourceWith('{"version":2,"rows":[]}');
      expect(source.hasLoginForm(), isTrue);
    });
  });

  group('旧版登录对话框布局', () {
    testWidgets('按钮行不得抛 ParentDataWidget 异常', (tester) async {
      // 给一个足够高的画布，避免溢出噪声干扰
      tester.view.physicalSize = const Size(800, 2000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final source = BookSource(bookSourceUrl: key, bookSourceName: 's')
        ..loginUi = '[{"type":"button","name":"登录","action":"登录"}]';

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sourceLoginViewModelProvider(key, type).overrideWith(
              () => _FakeSourceLoginViewModel(
                SourceLoginState(source: source, isLoading: false),
              ),
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: SourceLoginDialog(sourceKey: key, sourceType: type),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));

      // 修复前：Flexible 被 Padding 包住 → 运行时报
      // "Incorrect use of ParentDataWidget"
      expect(tester.takeException(), isNull);
      expect(find.byType(ElevatedButton), findsWidgets);
      // 顺带确认文案有本地化上下文（避免 getString 用到未初始化上下文）
      expect(
        Localizations.localeOf(tester.element(find.byType(Scaffold).first)),
        isNotNull,
      );
    });
  });
}

class _FakeSourceLoginViewModel extends SourceLoginViewModel {
  _FakeSourceLoginViewModel(this._initial);

  final SourceLoginState _initial;

  @override
  SourceLoginState build(String key, String type) => _initial;

  @override
  Future<void> initData() async {}
}
