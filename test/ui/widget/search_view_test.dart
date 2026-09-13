import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:legava_flutter/ui/widget/search_view.dart';

void main() {
  Widget buildView(AppSearchView view) {
    return MaterialApp(home: Scaffold(body: view));
  }

  group('AppSearchView', () {
    testWidgets('显示提示文本与搜索图标', (tester) async {
      await tester.pumpWidget(
        buildView(const AppSearchView(hintText: '搜索书名')),
      );
      expect(find.text('搜索书名'), findsOneWidget);
      expect(find.byIcon(Icons.search), findsOneWidget);
    });

    testWidgets('输入内容触发 onQueryChanged', (tester) async {
      String? query;
      await tester.pumpWidget(
        buildView(AppSearchView(onQueryChanged: (v) => query = v)),
      );

      await tester.enterText(find.byType(TextField), 'abc');
      await tester.pump();

      expect(query, 'abc');
    });

    testWidgets('提交触发 onSubmitted', (tester) async {
      String? submitted;
      await tester.pumpWidget(
        buildView(AppSearchView(onSubmitted: (v) => submitted = v)),
      );

      await tester.enterText(find.byType(TextField), 'xyz');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      expect(submitted, 'xyz');
    });

    testWidgets('外部传入的 controller 不被组件销毁', (tester) async {
      // 所有权语义：外部传入的 controller 由外部负责释放，
      // 组件不应在 dispose 中释放它，否则调用方后续使用会抛异常。
      final controller = TextEditingController();
      await tester.pumpWidget(
        buildView(AppSearchView(controller: controller)),
      );

      // 卸载组件以触发其 dispose
      await tester.pumpWidget(const SizedBox());

      expect(
        () => controller.text = 'still usable',
        returnsNormally,
        reason: '外部 controller 应保持可用，不应被组件 dispose',
      );

      // 由外部自行释放
      controller.dispose();
    });

    testWidgets('未传 controller 时自行创建且可正常输入', (tester) async {
      await tester.pumpWidget(buildView(const AppSearchView()));
      await tester.enterText(find.byType(TextField), '内部控制器');
      await tester.pump();

      expect(find.text('内部控制器'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
