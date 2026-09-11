import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:legava_flutter/ui/widget/text/scroll_text_view.dart';

void main() {
  Widget buildView(ScrollTextView view) {
    return MaterialApp(home: Scaffold(body: view));
  }

  group('ScrollTextView', () {
    testWidgets('渲染文本内容', (tester) async {
      await tester.pumpWidget(
        buildView(const ScrollTextView(text: '短文本', maxLines: 3)),
      );
      expect(find.text('短文本'), findsOneWidget);
    });

    testWidgets('未超出行数时不包裹滚动视图', (tester) async {
      await tester.pumpWidget(
        buildView(const ScrollTextView(text: '短', maxLines: 5)),
      );
      // 文本未超出，应直接显示 SelectableText
      expect(find.byType(SingleChildScrollView), findsNothing);
      expect(find.byType(SelectableText), findsOneWidget);
    });

    testWidgets('超出行数时包裹为可滚动视图', (tester) async {
      final longText = '很长的文本内容' * 100;
      await tester.pumpWidget(
        buildView(ScrollTextView(text: longText, maxLines: 1)),
      );
      expect(find.byType(SingleChildScrollView), findsOneWidget);
    });

    testWidgets('maxLines 为 null 时始终可滚动', (tester) async {
      await tester.pumpWidget(
        buildView(const ScrollTextView(text: '任意文本')),
      );
      expect(find.byType(SingleChildScrollView), findsOneWidget);
    });
  });
}
