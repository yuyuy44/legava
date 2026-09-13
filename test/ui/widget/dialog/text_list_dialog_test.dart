import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:legava_flutter/ui/widget/dialog/text_list_dialog.dart';

void main() {
  Widget buildDialog(TextListDialog dialog) {
    return MaterialApp(home: Scaffold(body: dialog));
  }

  group('TextListDialog', () {
    testWidgets('渲染标题', (tester) async {
      await tester.pumpWidget(
        buildDialog(const TextListDialog(title: '日志', items: ['a'])),
      );
      expect(find.text('日志'), findsOneWidget);
    });

    testWidgets('渲染全部列表项', (tester) async {
      await tester.pumpWidget(
        buildDialog(const TextListDialog(
          title: '列表',
          items: ['第一条', '第二条', '第三条'],
        )),
      );

      expect(find.text('第一条'), findsOneWidget);
      expect(find.text('第二条'), findsOneWidget);
      expect(find.text('第三条'), findsOneWidget);
    });

    testWidgets('空列表只显示标题', (tester) async {
      await tester.pumpWidget(
        buildDialog(const TextListDialog(title: '空列表', items: [])),
      );

      expect(find.text('空列表'), findsOneWidget);
      expect(find.byType(SelectableText), findsNothing);
    });
  });
}
