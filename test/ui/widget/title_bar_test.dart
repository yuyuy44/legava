import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:legava_flutter/helpers/config/app_config.dart';
import 'package:legava_flutter/ui/widget/title_bar.dart';
import '../../helpers/i18n_test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppConfig.instance.init();
    initTestI18n();
  });

  Widget buildBar(AppTitleBar bar) {
    return MaterialApp(
      home: Scaffold(appBar: bar, body: const SizedBox()),
    );
  }

  group('AppTitleBar', () {
    testWidgets('渲染标题与副标题', (tester) async {
      await tester.pumpWidget(
        buildBar(const AppTitleBar(title: '标题', subtitle: '副标题')),
      );
      expect(find.text('标题'), findsOneWidget);
      expect(find.text('副标题'), findsOneWidget);
    });

    testWidgets('点击返回按钮触发回调', (tester) async {
      var backPressed = false;
      await tester.pumpWidget(
        buildBar(AppTitleBar(
          title: '标题',
          onBackPressed: () => backPressed = true,
        )),
      );

      await tester.tap(find.byIcon(Icons.arrow_back));
      expect(backPressed, isTrue, reason: 'onBackPressed 应被触发');
    });

    testWidgets('displayHomeAsUp 为 false 时不显示返回按钮', (tester) async {
      await tester.pumpWidget(
        buildBar(const AppTitleBar(title: '标题', displayHomeAsUp: false)),
      );
      expect(find.byIcon(Icons.arrow_back), findsNothing);
    });

    testWidgets('未传 actions 时不渲染菜单按钮', (tester) async {
      await tester.pumpWidget(buildBar(const AppTitleBar(title: '标题')));
      expect(find.byType(PopupMenuButton<String>), findsNothing);
    });

    test('copyWith 覆盖指定字段并保留其余字段', () {
      const bar = AppTitleBar(
        title: '原标题',
        subtitle: '原副标题',
        displayHomeAsUp: false,
      );

      final copied = bar.copyWith(title: '新标题');

      expect(copied.title, '新标题');
      expect(copied.subtitle, '原副标题', reason: '未覆盖的字段应保留');
      expect(copied.displayHomeAsUp, isFalse, reason: '未覆盖的字段应保留');
    });
  });
}
