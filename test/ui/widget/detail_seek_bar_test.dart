import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:legava_flutter/helpers/config/app_config.dart';
import 'package:legava_flutter/ui/widget/detail_seek_bar.dart';
import '../../helpers/i18n_test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppConfig.instance.init();
    initTestI18n();
  });

  Widget buildBar({
    required int progress,
    int max = 100,
    String Function(int)? valueFormat,
    ValueChanged<int>? onChanged,
  }) {
    return MaterialApp(
      home: Scaffold(
        body: DetailSeekBar(
          title: '字号',
          progress: progress,
          max: max,
          valueFormat: valueFormat,
          onChanged: onChanged,
        ),
      ),
    );
  }

  group('DetailSeekBar', () {
    testWidgets('显示标题与默认数值', (tester) async {
      await tester.pumpWidget(buildBar(progress: 18));
      expect(find.text('字号'), findsOneWidget);
      expect(find.text('18'), findsOneWidget);
    });

    testWidgets('使用 valueFormat 格式化数值', (tester) async {
      await tester.pumpWidget(
        buildBar(progress: 18, valueFormat: (v) => '${v}sp'),
      );
      expect(find.text('18sp'), findsOneWidget);
    });

    testWidgets('点击加号数值 +1 并回调 onChanged', (tester) async {
      int? changed;
      await tester.pumpWidget(
        buildBar(progress: 18, onChanged: (v) => changed = v),
      );

      await tester.tap(find.byIcon(Icons.add));
      await tester.pump();

      expect(changed, 19);
      expect(find.text('19'), findsOneWidget);
    });

    testWidgets('点击减号数值 -1', (tester) async {
      int? changed;
      await tester.pumpWidget(
        buildBar(progress: 18, onChanged: (v) => changed = v),
      );

      await tester.tap(find.byIcon(Icons.remove));
      await tester.pump();

      expect(changed, 17);
    });

    testWidgets('达到上限时不再变化也不回调', (tester) async {
      int? changed;
      await tester.pumpWidget(
        buildBar(progress: 100, max: 100, onChanged: (v) => changed = v),
      );

      // 已达 max，_addProgress 中 clamp 后 next == _progress 会直接 return
      await tester.tap(find.byIcon(Icons.add));
      await tester.pump();

      expect(changed, isNull, reason: '已达上限，不应触发回调');
      expect(find.text('100'), findsOneWidget);
    });

    testWidgets('max 为 0 的边界不崩溃', (tester) async {
      await tester.pumpWidget(buildBar(progress: 5, max: 0));
      expect(tester.takeException(), isNull);
    });
  });
}
