import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/config/theme_config.dart';
import 'package:legava/ui/widget/text/stroke_text_view.dart';

import '../../../helpers/i18n_test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppConfig.instance.init();
    initTestI18n();
  });

  Widget buildView(StrokeTextView view) {
    return MaterialApp(home: Scaffold(body: view));
  }

  /// StrokeTextView 内部的 Container（承载边框与背景）
  Container containerOf(WidgetTester tester) {
    return tester
        .widgetList<Container>(
          find.descendant(
            of: find.byType(StrokeTextView),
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

  group('StrokeTextView', () {
    testWidgets('渲染文本内容', (tester) async {
      await tester.pumpWidget(buildView(const StrokeTextView(text: '标签')));
      expect(find.text('标签'), findsOneWidget);
    });

    testWidgets('禁用态使用灰色边框', (tester) async {
      await tester.pumpWidget(
        buildView(const StrokeTextView(text: 'X', isDisabled: true)),
      );
      expect(borderColorOf(tester), Colors.grey.shade500);
    });

    testWidgets('选中态使用主题强调色边框', (tester) async {
      await tester.pumpWidget(
        buildView(const StrokeTextView(text: 'X', isSelected: true)),
      );
      expect(borderColorOf(tester), Color(ThemeConfig.getAccentColor()));
    });

    testWidgets('禁用优先于选中', (tester) async {
      await tester.pumpWidget(
        buildView(
          const StrokeTextView(text: 'X', isDisabled: true, isSelected: true),
        ),
      );
      expect(
        borderColorOf(tester),
        Colors.grey.shade500,
        reason: '同时禁用与选中时，禁用样式应优先生效',
      );
    });

    testWidgets('自定义 strokeColor 覆盖状态默认值', (tester) async {
      await tester.pumpWidget(
        buildView(
          const StrokeTextView(
            text: 'X',
            isDisabled: true,
            strokeColor: Colors.red,
          ),
        ),
      );
      expect(borderColorOf(tester), Colors.red);
    });

    testWidgets('按下时显示半透明背景，抬起后恢复', (tester) async {
      await tester.pumpWidget(buildView(const StrokeTextView(text: 'X')));

      final normal = bgColorOf(tester);

      final gesture = await tester.press(find.byType(StrokeTextView));
      await tester.pump();
      expect(bgColorOf(tester), isNot(normal), reason: '按下时应叠加半透明背景');

      await gesture.up();
      await tester.pump();
      expect(bgColorOf(tester), normal, reason: '抬起后背景应恢复');
    });
  });
}
