import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:legava_flutter/helpers/config/app_config.dart';
import 'package:legava_flutter/ui/widget/reader_info_bar_view.dart';
import '../../helpers/i18n_test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppConfig.instance.init();
    initTestI18n();
  });

  Widget buildBar(ReaderInfoBarView bar) {
    return MaterialApp(home: Scaffold(body: bar));
  }

  group('ReaderInfoBarView', () {
    testWidgets('渲染不报错（内容为自绘）', (tester) async {
      await tester.pumpWidget(
        buildBar(const ReaderInfoBarView(label: '1 / 100')),
      );
      expect(find.byType(ReaderInfoBarView), findsOneWidget);
      expect(find.byType(CustomPaint), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('居左 / 居中两种对齐都能渲染', (tester) async {
      await tester.pumpWidget(
        buildBar(const ReaderInfoBarView(
          label: '1 / 100',
          textInfoAlignment: InfoBarAlignment.left,
        )),
      );
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        buildBar(const ReaderInfoBarView(
          label: '1 / 100',
          textInfoAlignment: InfoBarAlignment.center,
        )),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('销毁后不留挂起定时器', (tester) async {
      // 该组件内部使用 Timer.periodic 每分钟更新时间。
      // 若 dispose 未取消定时器，本用例会在结束时因「pending timer」失败，
      // 因此它固化了「定时器必须被释放」这一行为。
      await tester.pumpWidget(
        buildBar(const ReaderInfoBarView(label: '1 / 100')),
      );
      expect(tester.takeException(), isNull);

      // 替换为空白以卸载组件，触发 dispose
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    });
  });
}
