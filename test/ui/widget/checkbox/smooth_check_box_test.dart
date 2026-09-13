import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:legava_flutter/helpers/config/app_config.dart';
import 'package:legava_flutter/ui/widget/checkbox/smooth_check_box.dart';
import '../../../helpers/i18n_test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppConfig.instance.init();
    initTestI18n();
  });

  Widget buildBox(SmoothCheckBox box) {
    return MaterialApp(home: Scaffold(body: box));
  }

  group('SmoothCheckBox', () {
    testWidgets('渲染自定义绘制的复选框', (tester) async {
      await tester.pumpWidget(buildBox(const SmoothCheckBox()));
      expect(find.byType(SmoothCheckBox), findsOneWidget);
      expect(find.byType(CustomPaint), findsWidgets);
    });

    testWidgets('未选中时点击回调 true', (tester) async {
      bool? result;
      await tester.pumpWidget(
        buildBox(SmoothCheckBox(onChanged: (v) => result = v)),
      );

      await tester.tap(find.byType(SmoothCheckBox));
      await tester.pump();

      expect(result, isTrue);
    });

    testWidgets('已选中时点击回调 false', (tester) async {
      bool? result;
      await tester.pumpWidget(
        buildBox(SmoothCheckBox(value: true, onChanged: (v) => result = v)),
      );

      await tester.tap(find.byType(SmoothCheckBox));
      await tester.pump();

      expect(result, isFalse);
    });

    testWidgets('连续两次点击回到初始状态', (tester) async {
      final values = <bool>[];
      await tester.pumpWidget(
        buildBox(SmoothCheckBox(onChanged: values.add)),
      );

      await tester.tap(find.byType(SmoothCheckBox));
      await tester.pump();
      await tester.tap(find.byType(SmoothCheckBox));
      await tester.pump();

      expect(values, [true, false]);
    });

    testWidgets('未传 onChanged 时点击不崩溃', (tester) async {
      await tester.pumpWidget(buildBox(const SmoothCheckBox()));
      await tester.tap(find.byType(SmoothCheckBox));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('点击后动画推进不报错', (tester) async {
      await tester.pumpWidget(buildBox(const SmoothCheckBox()));
      await tester.tap(find.byType(SmoothCheckBox));
      // 推进动画时长（默认 duration=300ms）
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
    });
  });
}
