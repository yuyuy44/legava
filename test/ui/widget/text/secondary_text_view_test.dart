import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:legava_flutter/helpers/config/app_config.dart';
import 'package:legava_flutter/ui/widget/text/secondary_text_view.dart';
import '../../../helpers/i18n_test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppConfig.instance.init();
    initTestI18n();
  });

  Widget buildView(SecondaryTextView view) {
    return MaterialApp(home: Scaffold(body: view));
  }

  group('SecondaryTextView', () {
    testWidgets('渲染文本内容', (tester) async {
      await tester.pumpWidget(
        buildView(const SecondaryTextView(text: '次要文本')),
      );
      expect(find.text('次要文本'), findsOneWidget);
    });

    testWidgets('保留自定义 style 的字号', (tester) async {
      await tester.pumpWidget(
        buildView(const SecondaryTextView(
          text: 'X',
          style: TextStyle(fontSize: 18),
        )),
      );

      final text = tester.widget<Text>(find.text('X'));
      // 内部用 style.copyWith(color:...)，字号应被保留
      expect(text.style?.fontSize, 18);
    });

    testWidgets('文本颜色非空（取自主题次要色）', (tester) async {
      await tester.pumpWidget(buildView(const SecondaryTextView(text: 'X')));
      final text = tester.widget<Text>(find.text('X'));
      expect(text.style?.color, isNotNull);
    });
  });
}
