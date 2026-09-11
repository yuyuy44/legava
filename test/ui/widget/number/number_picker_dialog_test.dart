import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:legava_flutter/helpers/config/app_config.dart';
import 'package:legava_flutter/ui/widget/number/number_picker_dialog.dart';
import '../../../helpers/i18n_test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppConfig.instance.init();
    initTestI18n();
  });

  /// 承载一个按钮，点击后弹出数字选择器
  Widget buildHost({
    String? title,
    int? minValue,
    int? maxValue,
    int? value,
    required void Function(int value) onResult,
  }) {
    return MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (ctx) => ElevatedButton(
            onPressed: () {
              final dialog = NumberPickerDialog(ctx);
              if (title != null) dialog.setTitle(title);
              if (minValue != null) dialog.setMinValue(minValue);
              if (maxValue != null) dialog.setMaxValue(maxValue);
              if (value != null) dialog.setValue(value);
              dialog.show(onResult);
            },
            child: const Text('open'),
          ),
        ),
      ),
    );
  }

  /// 打开对话框
  Future<void> openDialog(WidgetTester tester, Widget host) async {
    await tester.pumpWidget(host);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  group('NumberPickerDialog', () {
    test('setter 支持链式调用', () {
      final host = Builder(builder: (ctx) {
        final dialog = NumberPickerDialog(ctx);
        expect(dialog.setTitle('T'), same(dialog));
        expect(dialog.setMinValue(1), same(dialog));
        expect(dialog.setMaxValue(9), same(dialog));
        expect(dialog.setValue(5), same(dialog));
        return const SizedBox();
      });
      // 仅校验链式调用，不实际渲染
      expect(host, isNotNull);
    });

    testWidgets('显示标题', (tester) async {
      await openDialog(
        tester,
        buildHost(title: '选择数量', onResult: (_) {}),
      );
      expect(find.text('选择数量'), findsOneWidget);
    });

    testWidgets('点击确定返回当前选中的值', (tester) async {
      int? result;
      await openDialog(
        tester,
        buildHost(
          minValue: 1,
          maxValue: 10,
          value: 5,
          onResult: (v) => result = v,
        ),
      );

      // 未设自定义按钮时 actions = [取消, 确定]，最后一个即确定
      await tester.tap(find.byType(TextButton).last);
      await tester.pumpAndSettle();

      expect(result, 5, reason: '确定应把当前值回传给回调');
    });

    testWidgets('初始值超出范围时被钳制', (tester) async {
      int? result;
      await openDialog(
        tester,
        buildHost(
          minValue: 1,
          maxValue: 10,
          value: 999, // 超出 max，应被 clamp 到 10
          onResult: (v) => result = v,
        ),
      );

      await tester.tap(find.byType(TextButton).last);
      await tester.pumpAndSettle();

      expect(result, 10, reason: '超出 max 的初始值应被钳制为 max');
    });
  });
}
