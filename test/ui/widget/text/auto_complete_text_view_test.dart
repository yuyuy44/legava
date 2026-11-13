import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/ui/widget/text/auto_complete_text_view.dart';

import '../../../helpers/i18n_test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppConfig.instance.init();
    initTestI18n();
  });

  Widget buildView(AppAutoCompleteTextView view) {
    return MaterialApp(home: Scaffold(body: view));
  }

  group('AppAutoCompleteTextView', () {
    testWidgets('渲染输入框与提示文本', (tester) async {
      await tester.pumpWidget(
        buildView(
          const AppAutoCompleteTextView(options: ['a', 'b'], hintText: '输入或选择'),
        ),
      );

      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('输入或选择'), findsOneWidget);
    });

    testWidgets('聚焦后展示全部选项', (tester) async {
      await tester.pumpWidget(
        buildView(const AppAutoCompleteTextView(options: ['选项A', '选项B'])),
      );

      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();

      expect(find.text('选项A'), findsOneWidget);
      expect(find.text('选项B'), findsOneWidget);
    });

    testWidgets('输入后按包含关系过滤', (tester) async {
      await tester.pumpWidget(
        buildView(const AppAutoCompleteTextView(options: ['alpha', 'beta'])),
      );

      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'al');
      await tester.pumpAndSettle();

      expect(find.text('alpha'), findsOneWidget);
      expect(find.text('beta'), findsNothing);
    });

    testWidgets('点击选项触发 onSelected', (tester) async {
      String? selected;
      await tester.pumpWidget(
        buildView(
          AppAutoCompleteTextView(
            options: const ['书源A'],
            onSelected: (v) => selected = v,
          ),
        ),
      );

      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();

      await tester.tap(find.text('书源A'));
      await tester.pumpAndSettle();

      expect(selected, '书源A');
    });

    testWidgets('delCallBack 为 null 时不显示删除图标', (tester) async {
      await tester.pumpWidget(
        buildView(const AppAutoCompleteTextView(options: ['选项A'])),
      );

      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();

      expect(
        find.byIcon(Icons.delete),
        findsNothing,
        reason: '未传 delCallBack 时应隐藏删除按钮',
      );
    });

    testWidgets('传入 delCallBack 时显示删除图标并触发回调', (tester) async {
      String? deleted;
      await tester.pumpWidget(
        buildView(
          AppAutoCompleteTextView(
            options: const ['待删除项'],
            delCallBack: (v) => deleted = v,
          ),
        ),
      );

      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.delete), findsOneWidget);

      await tester.tap(find.byIcon(Icons.delete));
      await tester.pumpAndSettle();

      expect(deleted, '待删除项');
    });
  });
}
