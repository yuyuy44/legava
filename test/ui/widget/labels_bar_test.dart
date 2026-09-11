import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:legava_flutter/helpers/config/app_config.dart';
import 'package:legava_flutter/ui/widget/labels_bar.dart';
import 'package:legava_flutter/ui/widget/text/accent_bg_text_view.dart';
import '../../helpers/i18n_test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    // AppConfig 走 SharedPreferences，测试中用内存实现替代平台通道
    SharedPreferences.setMockInitialValues({});
    await AppConfig.instance.init();
    initTestI18n();
  });

  Widget buildLabels(List<String> labels) {
    return MaterialApp(
      home: Scaffold(body: LabelsBar(labels: labels)),
    );
  }

  group('LabelsBar', () {
    testWidgets('空标签列表不渲染任何标签', (tester) async {
      await tester.pumpWidget(buildLabels(const []));
      // labels 为空时直接返回 SizedBox.shrink()
      expect(find.byType(AccentBgTextView), findsNothing);
    });

    testWidgets('渲染全部标签文本', (tester) async {
      await tester.pumpWidget(buildLabels(const ['玄幻', '完结', 'VIP']));
      expect(find.text('玄幻'), findsOneWidget);
      expect(find.text('完结'), findsOneWidget);
      expect(find.text('VIP'), findsOneWidget);
    });

    testWidgets('标签数量与传入的 labels 一致', (tester) async {
      await tester.pumpWidget(buildLabels(const ['A', 'B']));
      expect(find.byType(AccentBgTextView), findsNWidgets(2));
    });
  });
}
