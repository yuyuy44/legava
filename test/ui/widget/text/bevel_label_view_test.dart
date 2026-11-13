import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/ui/widget/text/bevel_label_view.dart';

import '../../../helpers/i18n_test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppConfig.instance.init();
    initTestI18n();
  });

  Widget buildView(BevelLabelView view) {
    return MaterialApp(
      home: Scaffold(body: SizedBox(width: 100, height: 100, child: view)),
    );
  }

  group('BevelLabelView', () {
    testWidgets('渲染不报错（内容为自绘）', (tester) async {
      await tester.pumpWidget(buildView(const BevelLabelView(label: '推荐')));

      expect(find.byType(BevelLabelView), findsOneWidget);
      expect(find.byType(CustomPaint), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('8 种模式都能正常渲染', (tester) async {
      // 4 个角落 × 2 种填充方式
      expect(BevelLabelMode.values.length, 8);

      for (final mode in BevelLabelMode.values) {
        await tester.pumpWidget(
          buildView(BevelLabelView(label: 'X', mode: mode)),
        );
        expect(tester.takeException(), isNull, reason: '$mode 渲染不应抛异常');
      }
    });

    testWidgets('自定义颜色与字号不报错', (tester) async {
      await tester.pumpWidget(
        buildView(
          const BevelLabelView(
            label: 'X',
            mode: BevelLabelMode.leftTopFill,
            backgroundColor: Colors.red,
            textColor: Colors.white,
            textSize: 14,
            corner: 4,
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });
}
