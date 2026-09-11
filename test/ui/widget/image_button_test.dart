import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:legava_flutter/ui/widget/image/image_button.dart';

void main() {
  /// 包裹成可渲染的最小应用
  Widget buildButton({
    bool enabled = true,
    VoidCallback? onPressed,
    Widget child = const Text('btn'),
  }) {
    return MaterialApp(
      home: Scaffold(
        body: ImageButton(
          enabled: enabled,
          onPressed: onPressed,
          child: child,
        ),
      ),
    );
  }

  /// 取出渲染树中的 Opacity 组件，用于断言实际透明度
  double renderedOpacity(WidgetTester tester) =>
      tester.widget<Opacity>(find.byType(Opacity)).opacity;

  group('ImageButton 渲染', () {
    testWidgets('enabled 时不透明（opacity 1.0）', (tester) async {
      await tester.pumpWidget(buildButton(enabled: true));

      expect(renderedOpacity(tester), 1.0);
    });

    testWidgets('disabled 时半透明（opacity 0.25）', (tester) async {
      await tester.pumpWidget(buildButton(enabled: false));

      // 对齐原项目：0x3F / 0xFF ≈ 0.25
      expect(renderedOpacity(tester), 0.25);
    });

    testWidgets('子组件被正常渲染', (tester) async {
      await tester.pumpWidget(buildButton());

      expect(find.text('btn'), findsOneWidget);
    });
  });

  group('ImageButton 交互', () {
    testWidgets('enabled 时点击触发回调', (tester) async {
      var tapped = 0;
      await tester.pumpWidget(buildButton(onPressed: () => tapped++));

      await tester.tap(find.text('btn'));
      await tester.pump();

      expect(tapped, 1);
    });

    testWidgets('disabled 时点击不触发回调', (tester) async {
      var tapped = 0;
      await tester.pumpWidget(
        buildButton(enabled: false, onPressed: () => tapped++),
      );

      await tester.tap(find.text('btn'));
      await tester.pump();

      // 关键断言：禁用态必须拦截点击（原项目 enabled=false 时不可点）
      expect(tapped, 0);
    });

    testWidgets('未传 onPressed 时点击不报错', (tester) async {
      await tester.pumpWidget(buildButton(enabled: true));

      await tester.tap(find.text('btn'));
      await tester.pump();

      expect(tester.takeException(), isNull);
    });
  });
}
