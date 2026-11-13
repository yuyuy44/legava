import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/ui/widget/dialog/variable_dialog.dart';

import '../../../helpers/i18n_test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppConfig.instance.init();
    initTestI18n();
  });

  Widget buildDialog(VariableDialog dialog) {
    return MaterialApp(home: Scaffold(body: dialog));
  }

  group('VariableDialog', () {
    testWidgets('渲染标题与注释', (tester) async {
      await tester.pumpWidget(
        buildDialog(
          const VariableDialog(
            title: '编辑变量',
            variableKey: 'k',
            comment: '这是注释说明',
          ),
        ),
      );

      expect(find.text('编辑变量'), findsOneWidget);
      expect(find.text('这是注释说明'), findsOneWidget);
    });

    testWidgets('输入框预填已有变量值', (tester) async {
      await tester.pumpWidget(
        buildDialog(
          const VariableDialog(
            title: '编辑变量',
            variableKey: 'k',
            variable: '原值',
            comment: 'c',
          ),
        ),
      );

      final textField = tester.widget<TextField>(find.byType(TextField));
      expect(textField.controller?.text, '原值');
    });

    testWidgets('未传变量值时输入框为空', (tester) async {
      await tester.pumpWidget(
        buildDialog(
          const VariableDialog(title: '编辑变量', variableKey: 'k', comment: 'c'),
        ),
      );

      final textField = tester.widget<TextField>(find.byType(TextField));
      expect(textField.controller?.text, isEmpty);
    });

    testWidgets('点击保存回调键名与当前值', (tester) async {
      final recorder = _Recorder();
      await tester.pumpWidget(
        buildDialog(
          VariableDialog(
            title: '编辑变量',
            variableKey: 'bookSourceName',
            variable: '旧',
            comment: 'c',
            callback: recorder,
          ),
        ),
      );

      await tester.enterText(find.byType(TextField), '新值');
      await tester.pump();

      await tester.tap(find.byIcon(Icons.save));
      await tester.pumpAndSettle();

      expect(recorder.calls, 1);
      expect(recorder.key, 'bookSourceName');
      expect(recorder.value, '新值', reason: '应回传编辑后的值而非初始值');
    });

    testWidgets('未传回调时点击保存不崩溃', (tester) async {
      await tester.pumpWidget(
        buildDialog(
          const VariableDialog(title: '编辑变量', variableKey: 'k', comment: 'c'),
        ),
      );

      await tester.tap(find.byIcon(Icons.save));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  });
}

/// 记录回调结果的测试用实现
class _Recorder implements VariableDialogCallback {
  String? key;
  String? value;
  int calls = 0;

  @override
  void setVariable(String key, String? variable) {
    calls++;
    this.key = key;
    value = variable;
  }
}
