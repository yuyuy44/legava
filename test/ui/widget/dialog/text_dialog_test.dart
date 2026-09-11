import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:legava_flutter/helpers/config/app_config.dart';
import 'package:legava_flutter/ui/widget/dialog/text_dialog.dart';
import '../../../helpers/i18n_test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppConfig.instance.init();
    initTestI18n();
  });

  Widget buildDialog(TextDialog dialog) {
    return MaterialApp(home: Scaffold(body: dialog));
  }

  group('TextDialog', () {
    testWidgets('渲染标题与文本内容', (tester) async {
      await tester.pumpWidget(
        buildDialog(const TextDialog(
          title: '标题',
          content: '正文内容',
          mode: TextDialogMode.text,
        )),
      );
      expect(find.text('标题'), findsOneWidget);
      expect(find.text('正文内容'), findsOneWidget);
    });

    testWidgets('time 为 0 时不显示倒计时徽章', (tester) async {
      await tester.pumpWidget(
        buildDialog(const TextDialog(
          title: '标题',
          content: '正文',
          mode: TextDialogMode.text,
          time: 0,
        )),
      );
      // 倒计时为 0 -> SizedBox.shrink()，不应出现任何秒数文本
      expect(find.text('0'), findsNothing);
    });

    testWidgets('倒计时每秒递减', (tester) async {
      await tester.pumpWidget(
        buildDialog(const TextDialog(
          title: '标题',
          content: '正文',
          mode: TextDialogMode.text,
          time: 3000,
        )),
      );

      // remainingTime ~/ 1000 -> 3
      expect(find.text('3'), findsOneWidget);

      // 推进 1 秒：3000 -> 2000
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('2'), findsOneWidget);

      // 再推进 1 秒：2000 -> 1000
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('1'), findsOneWidget);
    });

    testWidgets('超过 32KB 的内容被截断', (tester) async {
      final longContent = 'a' * (32 * 1024 + 100);
      await tester.pumpWidget(
        buildDialog(TextDialog(
          title: '标题',
          content: longContent,
          mode: TextDialogMode.text,
        )),
      );

      final selectable = tester.widget<SelectableText>(
        find.byType(SelectableText),
      );
      expect(
        selectable.data!.length,
        lessThan(longContent.length),
        reason: '超长内容应被截断后再展示',
      );
    });
  });
}
