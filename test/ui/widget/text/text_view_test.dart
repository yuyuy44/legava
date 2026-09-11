import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:legava_flutter/helpers/config/app_config.dart';
import 'package:legava_flutter/ui/widget/text/accent_text_view.dart';
import 'package:legava_flutter/ui/widget/text/primary_text_view.dart';
import 'package:legava_flutter/ui/widget/text/secondary_text_view.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    // 这三个组件都从 AppConfig 读主题色，测试中需用内存实现替代平台通道
    SharedPreferences.setMockInitialValues({});
    await AppConfig.instance.init();
  });

  Widget wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

  /// 取出渲染出的 Text 组件，用于断言样式
  Text renderedText(WidgetTester tester, String text) =>
      tester.widget<Text>(find.text(text));

  group('PrimaryTextView', () {
    testWidgets('渲染文本并应用主题主文本色', (tester) async {
      await tester.pumpWidget(wrap(const PrimaryTextView(text: 'hello')));

      final text = renderedText(tester, 'hello');
      expect(text.style?.color, isNotNull);
    });

    testWidgets('传入 style 时保留非颜色属性（fontSize/fontWeight）', (tester) async {
      await tester.pumpWidget(
        wrap(
          const PrimaryTextView(
            text: 'hello',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
        ),
      );

      final text = renderedText(tester, 'hello');
      // 关键回归点：实现必须走 style.copyWith(color: ...)，
      // 若误写成 TextStyle(color: ...) 会丢掉这些属性。
      expect(text.style?.fontSize, 22);
      expect(text.style?.fontWeight, FontWeight.bold);
    });

    testWidgets('传入 style 时颜色仍被主题色覆盖', (tester) async {
      await tester.pumpWidget(
        wrap(
          const PrimaryTextView(
            text: 'hello',
            style: TextStyle(fontSize: 22, color: Colors.red),
          ),
        ),
      );

      final text = renderedText(tester, 'hello');
      // 显式指定的 red 应被主题主文本色替换，但字号保留
      expect(text.style?.color, isNot(Colors.red));
      expect(text.style?.fontSize, 22);
    });
  });

  group('SecondaryTextView', () {
    testWidgets('渲染文本并应用主题次文本色', (tester) async {
      await tester.pumpWidget(wrap(const SecondaryTextView(text: 'world')));

      expect(renderedText(tester, 'world').style?.color, isNotNull);
    });

    testWidgets('传入 style 时保留非颜色属性', (tester) async {
      await tester.pumpWidget(
        wrap(
          const SecondaryTextView(
            text: 'world',
            style: TextStyle(fontSize: 14, fontStyle: FontStyle.italic),
          ),
        ),
      );

      final text = renderedText(tester, 'world');
      expect(text.style?.fontSize, 14);
      expect(text.style?.fontStyle, FontStyle.italic);
    });

    testWidgets('主/次文本色均取自主题（不强制要求不同）', (tester) async {
      // 注意：不要断言「次要文本色必须与主文本色不同」。
      // ColorUtils 注释已说明，原项目在深色背景下 getSecondaryTextColor
      // 返回 md_dark_primary_text(#FFFFFFFF) 而非 md_dark_secondary(#B3FFFFFF)，
      // 与 getPrimaryTextColor 完全一致，此处是严格对齐原项目的既定行为。
      await tester.pumpWidget(
        wrap(
          const Column(
            children: [
              PrimaryTextView(text: 'p'),
              SecondaryTextView(text: 's'),
            ],
          ),
        ),
      );

      final primary = renderedText(tester, 'p').style?.color;
      final secondary = renderedText(tester, 's').style?.color;
      expect(primary, isNotNull);
      expect(secondary, isNotNull);
    });
  });

  group('AccentTextView', () {
    testWidgets('渲染文本并应用强调色', (tester) async {
      await tester.pumpWidget(wrap(const AccentTextView(text: 'accent')));

      expect(renderedText(tester, 'accent').style?.color, isNotNull);
    });

    testWidgets('传入 style 时保留非颜色属性', (tester) async {
      await tester.pumpWidget(
        wrap(
          const AccentTextView(
            text: 'accent',
            style: TextStyle(fontSize: 18),
          ),
        ),
      );

      expect(renderedText(tester, 'accent').style?.fontSize, 18);
    });
  });
}
