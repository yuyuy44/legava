import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:legava_flutter/helpers/config/app_config.dart';
import 'package:legava_flutter/ui/widget/popup_action.dart';
import '../../helpers/i18n_test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppConfig.instance.init();
    initTestI18n();
  });

  const items = [
    SelectItem<String>(title: '复制', value: 'copy'),
    SelectItem<String>(title: '删除', value: 'delete'),
  ];

  Future<PopupAction> prepareMenu(
    WidgetTester tester,
    void Function(String) onTap,
  ) async {
    late BuildContext ctx;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (c) {
              ctx = c;
              return const SizedBox.expand();
            },
          ),
        ),
      ),
    );
    final popup =
        PopupAction(context: ctx, items: items, onActionClick: onTap);
    popup.show(position: Offset.zero);
    await tester.pump();
    return popup;
  }

  group('SelectItem', () {
    test('toString 返回标题', () {
      expect(
        const SelectItem<String>(title: '复制', value: 'copy').toString(),
        '复制',
      );
    });

    test('value 可为任意类型', () {
      const item = SelectItem<int>(title: '十', value: 10);
      expect(item.value, 10);
      expect(item.title, '十');
    });
  });

  group('PopupAction', () {
    testWidgets('未显示时 dismiss 安全', (tester) async {
      late BuildContext ctx;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (c) {
                ctx = c;
                return const SizedBox();
              },
            ),
          ),
        ),
      );
      final popup = PopupAction(context: ctx, items: items);

      expect(() => popup.dismiss(), returnsNormally);
    });

    testWidgets('show 后渲染全部菜单项', (tester) async {
      await prepareMenu(tester, (_) {});

      expect(find.text('复制'), findsOneWidget);
      expect(find.text('删除'), findsOneWidget);
    });

    testWidgets('点击菜单项触发回调', (tester) async {
      String? clicked;
      await prepareMenu(tester, (v) => clicked = v);

      await tester.tap(find.text('删除'));
      await tester.pump();

      expect(clicked, 'delete');
    });

    testWidgets('点击菜单项后自动关闭', (tester) async {
      await prepareMenu(tester, (_) {});

      await tester.tap(find.text('复制'));
      await tester.pumpAndSettle();

      expect(find.text('复制'), findsNothing);
    });

    testWidgets('点击外部区域关闭菜单', (tester) async {
      await prepareMenu(tester, (_) {});

      // 菜单位于左上角(0,0)，点击右下角空白处即外部区域
      await tester.tapAt(const Offset(700, 550));
      await tester.pumpAndSettle();

      expect(find.text('复制'), findsNothing);
      expect(find.text('删除'), findsNothing);
    });
  });
}
