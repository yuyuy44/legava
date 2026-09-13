import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:legava_flutter/ui/widget/image/arc_view.dart';

void main() {
  Widget buildArc(ArcView view) {
    return MaterialApp(
      home: Scaffold(body: SizedBox(height: 100, width: 200, child: view)),
    );
  }

  group('ArcView', () {
    testWidgets('渲染自定义绘制的弧形', (tester) async {
      await tester.pumpWidget(buildArc(const ArcView()));
      expect(find.byType(ArcView), findsOneWidget);
      expect(find.byType(CustomPaint), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('底部弧形方向渲染不报错', (tester) async {
      await tester.pumpWidget(
        buildArc(const ArcView(
          arcHeight: 20,
          direction: ArcDirection.bottom,
        )),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('顶部弧形方向渲染不报错', (tester) async {
      await tester.pumpWidget(
        buildArc(const ArcView(
          arcHeight: 20,
          direction: ArcDirection.top,
        )),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('arcHeight 为 0 的边界不报错', (tester) async {
      await tester.pumpWidget(buildArc(const ArcView(arcHeight: 0)));
      expect(tester.takeException(), isNull);
    });
  });
}
