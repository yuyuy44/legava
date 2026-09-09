import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:legava_flutter/helpers/config/app_config.dart';
import 'package:legava_flutter/ui/widget/select_action_bar.dart';
import '../../helpers/i18n_test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    // AppConfig 走 SharedPreferences，测试中用内存实现替代平台通道
    SharedPreferences.setMockInitialValues({});
    await AppConfig.instance.init();
    initTestI18n();
  });

  /// 包裹成可渲染的最小应用
  Widget buildBar({
    int selectCount = 0,
    int allCount = 0,
    String mainActionText = '删除',
    List<PopupMenuEntry<String>>? actions,
    ValueChanged<String>? onActionSelected,
    ValueChanged<bool>? onSelectAll,
    VoidCallback? onRevertSelection,
    VoidCallback? onMainAction,
  }) {
    return MaterialApp(
      home: Scaffold(
        bottomNavigationBar: SelectActionBar(
          selectCount: selectCount,
          allCount: allCount,
          mainActionText: mainActionText,
          actions: actions,
          onActionSelected: onActionSelected,
          callback: SelectActionBarCallback(
            onSelectAll: onSelectAll ?? (_) {},
            onRevertSelection: onRevertSelection ?? () {},
            onClickSelectBarMainAction: onMainAction,
          ),
        ),
      ),
    );
  }

  group('SelectActionBar', () {
    testWidgets('渲染主操作文案与计数', (tester) async {
      await tester.pumpWidget(buildBar(selectCount: 3, allCount: 10));

      expect(find.text('删除'), findsOneWidget);
    });

    testWidgets('未全选时显示「全选」且含选中数与总数', (tester) async {
      await tester.pumpWidget(buildBar(selectCount: 3, allCount: 10));

      // 计数文案形如「全选（3/10）」，由 i18n 提供并替换 %1$d / %2$d
      final text = find
          .byWidgetPredicate((w) => w is Text && w.data?.contains('3') == true)
          .evaluate()
          .map((e) => (e.widget as Text).data)
          .join(' ');

      expect(text, contains('3'));
      expect(text, contains('10'));
    });

    testWidgets('全选时切换为「取消全选」文案', (tester) async {
      await tester.pumpWidget(buildBar(selectCount: 10, allCount: 10));

      final allTexts = tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => t.data ?? '')
          .join(' ');

      // i18n 未初始化时 t() 返回 key 本身；初始化后应为译文，
      // 两种情况都不应再出现硬编码英文 'Select all'
      expect(allTexts, isNot(contains('Select all(')));
      expect(allTexts, isNot(contains('Cancel select all(')));
    });

    testWidgets('点击主操作按钮触发回调', (tester) async {
      var mainActionCalled = false;
      await tester.pumpWidget(
        buildBar(
          selectCount: 1,
          allCount: 5,
          onMainAction: () => mainActionCalled = true,
        ),
      );

      await tester.tap(find.text('删除'));
      await tester.pump();

      expect(mainActionCalled, isTrue);
    });

    testWidgets('未选中时主操作不可点（selectCount == 0）', (tester) async {
      var mainActionCalled = false;
      await tester.pumpWidget(
        buildBar(
          selectCount: 0,
          allCount: 5,
          onMainAction: () => mainActionCalled = true,
        ),
      );

      await tester.tap(find.text('删除'));
      await tester.pump();

      expect(mainActionCalled, isFalse);
    });

    testWidgets('传入 actions 时渲染菜单按钮', (tester) async {
      await tester.pumpWidget(
        buildBar(
          selectCount: 1,
          allCount: 5,
          actions: const [
            PopupMenuItem<String>(value: 'top', child: Text('置顶')),
          ],
        ),
      );

      expect(find.byType(PopupMenuButton<String>), findsOneWidget);
    });
  });
}
