import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/ui/widget/select_action_bar.dart';

import '../../helpers/i18n_test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppConfig.instance.init();
    initTestI18n();
  });

  Widget buildBar(SelectActionBar bar) {
    return MaterialApp(home: Scaffold(body: bar));
  }

  SelectActionBar buildSample({
    int selectCount = 0,
    int allCount = 10,
    List<PopupMenuEntry<String>>? actions,
    _Recorder? recorder,
  }) {
    final r = recorder ?? _Recorder();
    return SelectActionBar(
      selectCount: selectCount,
      allCount: allCount,
      mainActionText: '删除',
      actions: actions,
      callback: SelectActionBarCallback(
        onSelectAll: (v) => r.selectAll = v,
        onRevertSelection: () => r.revertCount++,
        onClickSelectBarMainAction: () => r.mainCount++,
      ),
    );
  }

  group('SelectActionBar 选中态', () {
    testWidgets('未选中时复选框未勾选', (tester) async {
      await tester.pumpWidget(buildBar(buildSample()));

      expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isFalse);
    });

    testWidgets('全部选中时复选框勾选', (tester) async {
      await tester.pumpWidget(buildBar(buildSample(selectCount: 10)));

      expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);
    });

    testWidgets('部分选中时复选框未勾选', (tester) async {
      await tester.pumpWidget(buildBar(buildSample(selectCount: 5)));

      expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isFalse);
    });

    testWidgets('全选与取消全选的文案不同', (tester) async {
      await tester.pumpWidget(buildBar(buildSample()));
      final partial = tester.widget<Text>(
        find
            .descendant(
              of: find.byType(SelectActionBar),
              matching: find.byType(Text),
            )
            .first,
      );

      await tester.pumpWidget(buildBar(buildSample(selectCount: 10)));
      final all = tester.widget<Text>(
        find
            .descendant(
              of: find.byType(SelectActionBar),
              matching: find.byType(Text),
            )
            .first,
      );

      expect(all.data, isNot(partial.data), reason: '全选态应切换为「取消全选」文案');
    });
  });

  group('SelectActionBar 未选中时禁用操作', () {
    testWidgets('未选中时反选按钮禁用', (tester) async {
      await tester.pumpWidget(buildBar(buildSample()));

      // find.byIcon 命中的是 Icon，需上溯到 IconButton 才能取 onPressed
      final btn = tester.widget<IconButton>(
        find.ancestor(
          of: find.byIcon(Icons.swap_horiz),
          matching: find.byType(IconButton),
        ),
      );
      expect(btn.onPressed, isNull);
    });

    testWidgets('未选中时主操作按钮禁用', (tester) async {
      await tester.pumpWidget(buildBar(buildSample()));

      final btn = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
      expect(btn.onPressed, isNull, reason: '无选中项时不应允许执行批量操作');
    });

    testWidgets('未选中时更多菜单禁用', (tester) async {
      await tester.pumpWidget(
        buildBar(
          buildSample(
            actions: const [
              PopupMenuItem<String>(value: 'a', child: Text('A')),
            ],
          ),
        ),
      );

      // PopupMenuButton 是泛型，byType 必须带类型参数
      final menu = tester.widget<PopupMenuButton<String>>(
        find.byType(PopupMenuButton<String>),
      );
      expect(menu.enabled, isFalse);
    });
  });

  group('SelectActionBar 回调', () {
    testWidgets('点击复选框触发全选回调', (tester) async {
      final recorder = _Recorder();
      await tester.pumpWidget(buildBar(buildSample(recorder: recorder)));

      await tester.tap(find.byType(Checkbox));
      await tester.pump();

      expect(recorder.selectAll, isTrue);
    });

    testWidgets('全选态下点击复选框触发取消全选', (tester) async {
      final recorder = _Recorder();
      await tester.pumpWidget(
        buildBar(buildSample(selectCount: 10, recorder: recorder)),
      );

      await tester.tap(find.byType(Checkbox));
      await tester.pump();

      expect(recorder.selectAll, isFalse);
    });

    testWidgets('选中后点击反选触发回调', (tester) async {
      final recorder = _Recorder();
      await tester.pumpWidget(
        buildBar(buildSample(selectCount: 3, recorder: recorder)),
      );

      await tester.tap(find.byIcon(Icons.swap_horiz));
      await tester.pump();

      expect(recorder.revertCount, 1);
    });

    testWidgets('选中后点击主操作触发回调', (tester) async {
      final recorder = _Recorder();
      await tester.pumpWidget(
        buildBar(buildSample(selectCount: 3, recorder: recorder)),
      );

      await tester.tap(find.byType(ElevatedButton));
      await tester.pump();

      expect(recorder.mainCount, 1);
    });

    testWidgets('渲染主操作文案', (tester) async {
      await tester.pumpWidget(buildBar(buildSample(selectCount: 1)));

      expect(find.text('删除'), findsOneWidget);
    });
  });

  group('SelectActionBar 更多菜单', () {
    testWidgets('未传 actions 时不显示菜单', (tester) async {
      await tester.pumpWidget(buildBar(buildSample(selectCount: 1)));

      expect(find.byIcon(Icons.more_vert), findsNothing);
    });

    testWidgets('传入 actions 时显示菜单', (tester) async {
      await tester.pumpWidget(
        buildBar(
          buildSample(
            selectCount: 1,
            actions: const [
              PopupMenuItem<String>(value: 'a', child: Text('A')),
            ],
          ),
        ),
      );

      expect(find.byIcon(Icons.more_vert), findsOneWidget);
    });
  });
}

/// 记录回调的测试用实现
class _Recorder {
  bool? selectAll;
  int revertCount = 0;
  int mainCount = 0;
}
