import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:legava_flutter/helpers/config/app_config.dart';
import 'package:legava_flutter/ui/widget/text/accent_bg_text_view.dart';
import '../../../helpers/i18n_test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppConfig.instance.init();
    initTestI18n();
  });

  Widget buildView(AccentBgTextView view) {
    return MaterialApp(home: Scaffold(body: view));
  }

  /// 读取当前背景色（Container 的 BoxDecoration.color）
  Color currentBgColor(WidgetTester tester) {
    final container = tester.widget<Container>(
      find.descendant(
        of: find.byType(AccentBgTextView),
        matching: find.byType(Container),
      ),
    );
    return (container.decoration as BoxDecoration).color!;
  }

  group('AccentBgTextView', () {
    testWidgets('渲染文本内容', (tester) async {
      await tester.pumpWidget(
        buildView(const AccentBgTextView(text: '标签')),
      );
      expect(find.text('标签'), findsOneWidget);
    });

    testWidgets('点击触发 onTap 回调', (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        buildView(AccentBgTextView(text: '标签', onTap: () => tapped = true)),
      );

      await tester.tap(find.text('标签'));
      await tester.pump();

      expect(tapped, isTrue);
    });

    testWidgets('未传 onTap 时点击不崩溃', (tester) async {
      await tester.pumpWidget(buildView(const AccentBgTextView(text: '标签')));
      await tester.tap(find.text('标签'));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('按下时背景变暗，抬起后恢复', (tester) async {
      await tester.pumpWidget(buildView(const AccentBgTextView(text: '标签')));

      final normal = currentBgColor(tester);

      // 按下：_isPressed=true，背景使用 darkenColor(accentColor)
      // 用 press() 拿到手势句柄，以便后续手动 up()
      final gesture = await tester.press(find.text('标签'));
      await tester.pump();
      final pressed = currentBgColor(tester);
      expect(pressed, isNot(normal), reason: '按下时背景应变暗');

      // 抬起：恢复原背景色
      await gesture.up();
      await tester.pump();
      expect(currentBgColor(tester), normal, reason: '抬起后背景应恢复');
    });
  });
}
