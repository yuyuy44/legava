import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/config/theme_config.dart';
import 'package:legava/ui/widget/text/accent_stroke_text_view.dart';

import '../../../helpers/i18n_test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppConfig.instance.init();
    initTestI18n();
  });

  Widget buildView(AccentStrokeTextView view) {
    return MaterialApp(home: Scaffold(body: view));
  }

  Container containerOf(WidgetTester tester) {
    return tester
        .widgetList<Container>(
          find.descendant(
            of: find.byType(AccentStrokeTextView),
            matching: find.byType(Container),
          ),
        )
        .first;
  }

  BoxDecoration decorationOf(WidgetTester tester) =>
      containerOf(tester).decoration as BoxDecoration;

  Color borderColorOf(WidgetTester tester) =>
      (decorationOf(tester).border as Border).top.color;

  Color? bgColorOf(WidgetTester tester) => decorationOf(tester).color;

  group('AccentStrokeTextView', () {
    testWidgets('渲染文本内容', (tester) async {
      await tester.pumpWidget(
        buildView(const AccentStrokeTextView(text: '标签')),
      );
      expect(find.text('标签'), findsOneWidget);
    });

    testWidgets('启用态使用主题强调色描边', (tester) async {
      await tester.pumpWidget(buildView(const AccentStrokeTextView(text: 'X')));
      expect(borderColorOf(tester), Color(ThemeConfig.getAccentColor()));
    });

    testWidgets('禁用态使用禁用色描边', (tester) async {
      await tester.pumpWidget(
        buildView(const AccentStrokeTextView(text: 'X', enabled: false)),
      );
      // 非底部背景模式：disabled = md_light_disabled
      expect(borderColorOf(tester), const Color(0x61000000));
    });

    testWidgets('禁用且底部背景时按亮度取禁用色', (tester) async {
      await tester.pumpWidget(
        buildView(
          const AccentStrokeTextView(
            text: 'X',
            enabled: false,
            isBottomBackground: true,
          ),
        ),
      );

      final color = borderColorOf(tester);
      // 亮底 -> md_light_disabled(#61000000)；暗底 -> md_dark_disabled(#4DFFFFFF)
      expect(
        color == const Color(0x61000000) || color == const Color(0x4DFFFFFF),
        isTrue,
        reason: '应依据底部背景亮度二选一，实际为 $color',
      );
    });

    testWidgets('按下时叠加半透明背景，抬起恢复', (tester) async {
      await tester.pumpWidget(buildView(const AccentStrokeTextView(text: 'X')));

      // 默认透明
      expect(bgColorOf(tester), Colors.transparent);

      final gesture = await tester.press(find.byType(AccentStrokeTextView));
      await tester.pump();
      expect(bgColorOf(tester), const Color(0x30000000));

      await gesture.up();
      await tester.pump();
      expect(bgColorOf(tester), Colors.transparent);
    });
  });
}
