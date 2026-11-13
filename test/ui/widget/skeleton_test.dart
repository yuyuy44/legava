import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:legava/ui/widget/skeleton.dart';

void main() {
  Widget buildApp(Widget child) => MaterialApp(
    home: Scaffold(body: SizedBox.expand(child: child)),
  );

  group('SkeletonList', () {
    testWidgets('默认渲染 6 行占位', (tester) async {
      await tester.pumpWidget(buildApp(const SkeletonList()));

      // 每行 = 前导 1 个 + 主/副标题 2 个 = 3 个 SkeletonBox
      expect(find.byType(SkeletonBox), findsNWidgets(6 * 3));
    });

    testWidgets('可按 itemCount 指定行数', (tester) async {
      await tester.pumpWidget(buildApp(const SkeletonList(itemCount: 3)));

      expect(find.byType(SkeletonBox), findsNWidgets(3 * 3));
    });

    testWidgets('leading 为 false 时不含前导占位', (tester) async {
      await tester.pumpWidget(
        buildApp(const SkeletonList(itemCount: 2, leading: false)),
      );

      // 每行仅主/副标题 2 个
      expect(find.byType(SkeletonBox), findsNWidgets(2 * 2));
    });

    testWidgets('移除后不残留动画（防止 Ticker 泄漏）', (tester) async {
      await tester.pumpWidget(buildApp(const SkeletonList()));
      // 推进几帧让动画控制器处于活动状态
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // 替换为普通 widget，触发 dispose
      await tester.pumpWidget(buildApp(const SizedBox()));
      await tester.pump();

      // 若 AnimationController 未释放，debug 下会抛出 Ticker 泄漏断言
      expect(tester.takeException(), isNull);
    });
  });

  group('SkeletonBox', () {
    testWidgets('撑满父容器宽度时仍渲染', (tester) async {
      await tester.pumpWidget(buildApp(const SkeletonBox(height: 20)));

      expect(find.byType(SkeletonBox), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('在暗色主题下也能正常构建', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: Brightness.dark),
          home: const Scaffold(body: SkeletonBox(height: 20, width: 100)),
        ),
      );

      expect(find.byType(SkeletonBox), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
