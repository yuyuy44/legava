import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:legava_flutter/helpers/config/app_config.dart';
import 'package:legava_flutter/ui/widget/dialog/wait_dialog.dart';
import '../../../helpers/i18n_test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppConfig.instance.init();
    initTestI18n();
  });

  Widget buildDialog(WaitDialog dialog) {
    return MaterialApp(home: Scaffold(body: dialog));
  }

  group('WaitDialog', () {
    testWidgets('显示自定义提示文字', (tester) async {
      await tester.pumpWidget(buildDialog(const WaitDialog(message: '正在处理')));
      expect(find.text('正在处理'), findsOneWidget);
    });

    testWidgets('message 为空时回退为默认加载文案', (tester) async {
      await tester.pumpWidget(buildDialog(const WaitDialog()));

      final text = tester.widget<Text>(find.byType(Text));
      expect(
        text.data,
        isNotEmpty,
        reason: '空 message 应回退到默认加载文案而非空字符串',
      );
    });

    testWidgets('显示进度指示器', (tester) async {
      await tester.pumpWidget(buildDialog(const WaitDialog(message: '等待')));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });
  });
}
