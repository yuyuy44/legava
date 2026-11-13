import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:legava/ui/widget/title_bar.dart';

void main() {
  Widget buildBar(AppTitleBar bar) {
    return MaterialApp(
      home: Scaffold(appBar: bar, body: const SizedBox()),
    );
  }

  group('AppTitleBar 渲染', () {
    testWidgets('渲染标题', (tester) async {
      await tester.pumpWidget(buildBar(const AppTitleBar(title: '书架')));

      expect(find.text('书架'), findsOneWidget);
    });

    testWidgets('渲染副标题', (tester) async {
      await tester.pumpWidget(
        buildBar(const AppTitleBar(title: '书架', subtitle: '共 100 本')),
      );

      expect(find.text('共 100 本'), findsOneWidget);
    });

    testWidgets('未传副标题时只有标题文本', (tester) async {
      await tester.pumpWidget(buildBar(const AppTitleBar(title: '书架')));

      expect(find.text('书架'), findsOneWidget);
      expect(find.byType(Text), findsOneWidget);
    });

    testWidgets('默认显示返回按钮', (tester) async {
      await tester.pumpWidget(buildBar(const AppTitleBar(title: '书架')));

      expect(find.byIcon(Icons.arrow_back), findsOneWidget);
    });

    testWidgets('displayHomeAsUp 为 false 时不显示返回按钮', (tester) async {
      await tester.pumpWidget(
        buildBar(const AppTitleBar(title: '书架', displayHomeAsUp: false)),
      );

      expect(find.byIcon(Icons.arrow_back), findsNothing);
    });

    testWidgets('返回按钮触发自定义回调', (tester) async {
      var count = 0;
      await tester.pumpWidget(
        buildBar(AppTitleBar(title: '书架', onBackPressed: () => count++)),
      );

      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pump();

      expect(count, 1);
    });
  });

  group('AppTitleBar elevation 语义', () {
    testWidgets('不透明背景使用默认 elevation', (tester) async {
      await tester.pumpWidget(
        buildBar(
          const AppTitleBar(title: 't', backgroundColor: Color(0xFF2196F3)),
        ),
      );

      expect(tester.widget<AppBar>(find.byType(AppBar)).elevation, 4.0);
    });

    testWidgets('半透明背景使用极小 elevation', (tester) async {
      await tester.pumpWidget(
        buildBar(
          AppTitleBar(
            title: 't',
            backgroundColor: const Color(0xFF2196F3).withValues(alpha: 0.5),
          ),
        ),
      );

      expect(
        tester.widget<AppBar>(find.byType(AppBar)).elevation,
        0.1,
        reason: '对齐原项目：背景 alpha<255 时 elevation 应为 0.1',
      );
    });
  });

  group('AppTitleBar 菜单', () {
    testWidgets('未传 actions 时不显示菜单', (tester) async {
      await tester.pumpWidget(buildBar(const AppTitleBar(title: 't')));

      expect(find.byIcon(Icons.more_vert), findsNothing);
    });

    testWidgets('传入 actions 时显示菜单', (tester) async {
      await tester.pumpWidget(
        buildBar(
          const AppTitleBar(
            title: 't',
            actions: [PopupMenuItem<String>(value: 'a', child: Text('A'))],
          ),
        ),
      );

      expect(find.byIcon(Icons.more_vert), findsOneWidget);
    });
  });

  group('AppTitleBar 契约', () {
    test('preferredSize 高度为 kToolbarHeight', () {
      expect(
        const AppTitleBar(title: 't').preferredSize.height,
        kToolbarHeight,
      );
    });

    test('copyWith 覆盖指定字段并保留其余', () {
      const bar = AppTitleBar(title: '原', subtitle: '副');
      final copied = bar.copyWith(title: '新');

      expect(copied.title, '新');
      expect(copied.subtitle, '副', reason: '未指定字段应保留原值');
    });

    test('copyWith 保留非标题相关的配置', () {
      const bar = AppTitleBar(
        title: 't',
        displayHomeAsUp: false,
        fitStatusBar: false,
        fitNavigationBar: true,
      );
      final copied = bar.copyWith(title: '新');

      expect(copied.displayHomeAsUp, isFalse);
      expect(copied.fitStatusBar, isFalse);
      expect(
        copied.fitNavigationBar,
        isTrue,
        reason: 'copyWith 只声明了 4 个参数，其余配置必须原样继承',
      );
    });
  });
}
