import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:legava/ui/widget/shadow_layout.dart';

void main() {
  Widget buildLayout(ShadowLayout layout) {
    return MaterialApp(home: Scaffold(body: layout));
  }

  /// ShadowLayout 内部外层的 Padding（其 padding 由 shadowSide 按位计算得出）
  EdgeInsets paddingOf(WidgetTester tester) {
    final paddings = tester.widgetList<Padding>(
      find.descendant(
        of: find.byType(ShadowLayout),
        matching: find.byType(Padding),
      ),
    );
    return paddings.first.padding as EdgeInsets;
  }

  group('ShadowLayout', () {
    testWidgets('渲染子组件', (tester) async {
      await tester.pumpWidget(
        buildLayout(const ShadowLayout(child: Text('内容'))),
      );
      expect(find.text('内容'), findsOneWidget);
    });

    testWidgets('shadowSide 为 all 时四边都有内边距', (tester) async {
      await tester.pumpWidget(
        buildLayout(const ShadowLayout(shadowRadius: 5, child: Text('X'))),
      );

      // effect = shadowRadius + 5 = 10
      final padding = paddingOf(tester);
      expect(padding.left, 10);
      expect(padding.top, 10);
      expect(padding.right, 10);
      expect(padding.bottom, 10);
    });

    testWidgets('shadowSide 仅 left 时只左边有内边距', (tester) async {
      await tester.pumpWidget(
        buildLayout(
          const ShadowLayout(
            shadowRadius: 5,
            shadowSide: ShadowSide.left,
            child: Text('X'),
          ),
        ),
      );

      final padding = paddingOf(tester);
      expect(padding.left, 10);
      expect(padding.top, 0);
      expect(padding.right, 0);
      expect(padding.bottom, 0);
    });

    testWidgets('shadowDy 会累加到底部内边距', (tester) async {
      await tester.pumpWidget(
        buildLayout(
          const ShadowLayout(
            shadowSide: ShadowSide.bottom,
            shadowDy: 3,
            child: Text('X'),
          ),
        ),
      );

      final padding = paddingOf(tester);
      // effect = 0 + 5 = 5，再加上 shadowDy = 3
      expect(padding.bottom, 8);
      expect(padding.top, 0);
    });

    testWidgets('oval 形状渲染不报错', (tester) async {
      await tester.pumpWidget(
        buildLayout(
          const ShadowLayout(shadowShape: ShadowShape.oval, child: Text('X')),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });
}
