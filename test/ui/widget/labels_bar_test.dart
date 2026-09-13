import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:legava_flutter/helpers/config/app_config.dart';
import 'package:legava_flutter/ui/widget/labels_bar.dart';
import '../../helpers/i18n_test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppConfig.instance.init();
    initTestI18n();
  });

  Widget buildBar(LabelsBar bar) {
    return MaterialApp(home: Scaffold(body: bar));
  }

  group('LabelsBar', () {
    testWidgets('空标签列表不渲染内容', (tester) async {
      await tester.pumpWidget(buildBar(const LabelsBar(labels: [])));

      expect(find.byType(Wrap), findsNothing);
      expect(find.byType(Text), findsNothing);
    });

    testWidgets('渲染全部标签', (tester) async {
      await tester.pumpWidget(
        buildBar(const LabelsBar(labels: ['玄幻', '完结', 'VIP'])),
      );

      expect(find.text('玄幻'), findsOneWidget);
      expect(find.text('完结'), findsOneWidget);
      expect(find.text('VIP'), findsOneWidget);
    });

    testWidgets('使用 Wrap 实现流式布局', (tester) async {
      await tester.pumpWidget(buildBar(const LabelsBar(labels: ['A', 'B'])));

      final wrap = tester.widget<Wrap>(find.byType(Wrap));
      expect(wrap.spacing, 2.0, reason: '默认子项间距应为 2');
      expect(wrap.runSpacing, 2.0);
    });

    testWidgets('支持自定义间距与字号', (tester) async {
      await tester.pumpWidget(
        buildBar(const LabelsBar(labels: ['A'], spacing: 8.0, textSize: 16.0)),
      );

      final wrap = tester.widget<Wrap>(find.byType(Wrap));
      expect(wrap.spacing, 8.0);

      final text = tester.widget<Text>(find.text('A'));
      expect(text.style?.fontSize, 16.0);
    });

    testWidgets('默认字号为 12', (tester) async {
      await tester.pumpWidget(buildBar(const LabelsBar(labels: ['A'])));

      final text = tester.widget<Text>(find.text('A'));
      expect(text.style?.fontSize, 12.0);
    });
  });
}
