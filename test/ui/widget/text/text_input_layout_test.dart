import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:legava_flutter/helpers/config/app_config.dart';
import 'package:legava_flutter/ui/widget/text/text_input_layout.dart';
import '../../../helpers/i18n_test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppConfig.instance.init();
    initTestI18n();
  });

  Widget buildView(AppTextInputLayout view) {
    return MaterialApp(home: Scaffold(body: view));
  }

  group('AppTextInputLayout', () {
    testWidgets('渲染提示文本与标签', (tester) async {
      await tester.pumpWidget(
        buildView(const AppTextInputLayout(
          hintText: '请输入',
          labelText: '书源地址',
        )),
      );
      expect(find.text('请输入'), findsOneWidget);
      expect(find.text('书源地址'), findsOneWidget);
    });

    testWidgets('obscureText 为 true 时启用密码遮掩', (tester) async {
      await tester.pumpWidget(
        buildView(const AppTextInputLayout(obscureText: true)),
      );

      final textField = tester.widget<TextField>(find.byType(TextField));
      expect(textField.obscureText, isTrue);
    });

    testWidgets('默认不遮掩输入', (tester) async {
      await tester.pumpWidget(buildView(const AppTextInputLayout()));
      final textField = tester.widget<TextField>(find.byType(TextField));
      expect(textField.obscureText, isFalse);
    });

    testWidgets('可正常输入内容', (tester) async {
      final controller = TextEditingController();
      await tester.pumpWidget(
        buildView(AppTextInputLayout(controller: controller)),
      );

      await tester.enterText(find.byType(TextField), 'https://example.com');
      await tester.pump();

      expect(controller.text, 'https://example.com');
      controller.dispose();
    });
  });
}
