import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:legava_flutter/helpers/config/app_config.dart';
import 'package:legava_flutter/ui/widget/text/multiline_text_view.dart';
import '../../../helpers/i18n_test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppConfig.instance.init();
    initTestI18n();
  });

  /// 精确定位 MultilineTextView 内部的 Text
  Finder innerTextFinder() => find.descendant(
        of: find.byType(MultilineTextView),
        matching: find.byType(Text),
      );

  group('MultilineTextView', () {
    testWidgets('渲染文本内容', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 40,
              child: MultilineTextView(text: '多行文本内容'),
            ),
          ),
        ),
      );
      expect(find.text('多行文本内容'), findsOneWidget);
    });

    testWidgets('根据可用高度计算 maxLines', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 40, // 有限高度，应据此算出 maxLines
              child: MultilineTextView(text: '很长的文本内容'),
            ),
          ),
        ),
      );

      final text = tester.widget<Text>(innerTextFinder());
      expect(
        text.maxLines,
        isNotNull,
        reason: '高度有限时应计算出 maxLines',
      );
      expect(text.maxLines!, greaterThan(0));
      // 高度 40、单行约 14~20px，合理行数应在 1~4 之间
      expect(text.maxLines!, lessThanOrEqualTo(4));
    });

    testWidgets('高度无界时不限行数', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            // 垂直滚动容器给子级无界高度
            body: SingleChildScrollView(
              child: MultilineTextView(text: '文本内容'),
            ),
          ),
        ),
      );

      final text = tester.widget<Text>(innerTextFinder());
      expect(
        text.maxLines,
        isNull,
        reason: '高度无界（unbounded）时不应限制行数',
      );
    });
  });
}
