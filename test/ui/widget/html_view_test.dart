import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/ui/widget/html_view.dart';

/// 递归查找带点击识别器的 span
TextSpan? _findSpanWithRecognizer(InlineSpan span) {
  if (span is TextSpan) {
    if (span.recognizer != null) return span;
    for (final child in span.children ?? const <InlineSpan>[]) {
      final found = _findSpanWithRecognizer(child);
      if (found != null) return found;
    }
  }
  return null;
}

/// HTML 渲染器测试（`<usehtml>` 简介渲染）
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('HtmlRenderer.resolveUrl', () {
    test('绝对地址原样返回', () {
      expect(
        HtmlRenderer.resolveUrl('https://a.com/x.png', 'https://a.com/b/1'),
        'https://a.com/x.png',
      );
    });

    test('协议相对地址补 https', () {
      expect(
        HtmlRenderer.resolveUrl('//cdn.a.com/x.png', 'https://a.com/b/1'),
        'https://cdn.a.com/x.png',
      );
    });

    test('根相对地址按基准补全', () {
      expect(
        HtmlRenderer.resolveUrl('/img/x.png', 'https://a.com/b/1'),
        'https://a.com/img/x.png',
      );
    });

    test('路径相对地址按基准目录补全', () {
      expect(
        HtmlRenderer.resolveUrl('img/x.png', 'https://a.com/b/1'),
        'https://a.com/b/img/x.png',
      );
    });

    test('无基准且为相对地址返回 null', () {
      expect(HtmlRenderer.resolveUrl('img/x.png', null), isNull);
    });

    test('data URI 不渲染', () {
      expect(
        HtmlRenderer.resolveUrl('data:image/png;base64,AAA', 'https://a.com'),
        isNull,
      );
    });
  });

  group('HtmlView 渲染', () {
    testWidgets('段落与行内加粗渲染为文本', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: HtmlView(data: '<p>第一段<b>加粗</b></p><p>第二段</p>')),
        ),
      );
      expect(find.textContaining('第一段'), findsOneWidget);
      expect(find.textContaining('加粗'), findsOneWidget);
      expect(find.textContaining('第二段'), findsOneWidget);
    });

    testWidgets('标题按字号放大', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: HtmlView(data: '<h1>大标题</h1><p>正文</p>')),
        ),
      );
      final heading = tester.widget<Text>(
        find.byWidgetPredicate(
          (w) =>
              w is Text &&
              (w.data ?? w.textSpan?.toPlainText() ?? '').contains('大标题'),
        ),
      );
      expect(heading.style?.fontWeight, FontWeight.bold);
      expect(heading.style?.fontSize, greaterThan(14));
    });

    testWidgets('无序列表逐项渲染带符号', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: HtmlView(data: '<ul><li>甲</li><li>乙</li></ul>')),
        ),
      );
      expect(find.textContaining('甲'), findsOneWidget);
      expect(find.textContaining('乙'), findsOneWidget);
      expect(find.textContaining('•'), findsWidgets);
    });

    testWidgets('有序列表带序号', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: HtmlView(data: '<ol><li>一</li><li>二</li></ol>')),
        ),
      );
      expect(find.textContaining('1.'), findsOneWidget);
      expect(find.textContaining('2.'), findsOneWidget);
    });

    testWidgets('表格按行拼接单元格', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: HtmlView(
              data: '<table><tr><td>甲</td><td>乙</td></tr></table>',
            ),
          ),
        ),
      );
      expect(find.textContaining('甲 · 乙', findRichText: true), findsOneWidget);
    });

    testWidgets('空内容不产生 Widget', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: HtmlView(data: '   ')),
        ),
      );
      expect(find.byType(Text), findsNothing);
    });

    testWidgets('未知标签保留文本', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: HtmlView(data: '<section><p>内容<foo>尾巴</foo></p></section>'),
          ),
        ),
      );
      expect(find.textContaining('内容'), findsOneWidget);
      expect(find.textContaining('尾巴'), findsOneWidget);
    });

    testWidgets('链接渲染为可点击文本', (tester) async {
      String? tapped;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HtmlView(
              data: '<p>看<a href="https://a.com">这里</a></p>',
              onTapLink: (url) => tapped = url,
            ),
          ),
        ),
      );
      expect(find.textContaining('这里', findRichText: true), findsOneWidget);

      // 链接识别器挂在 span 上：直接取出并触发，避免依赖点击命中位置
      final text = tester.widget<Text>(
        find.byWidgetPredicate(
          (w) => w is Text && (w.textSpan?.toPlainText() ?? '').contains('这里'),
        ),
      );
      final linkSpan = _findSpanWithRecognizer(text.textSpan!);
      expect(linkSpan, isNotNull, reason: '链接应带 TapGestureRecognizer');
      (linkSpan!.recognizer! as TapGestureRecognizer).onTap!();
      expect(tapped, 'https://a.com');
    });

    testWidgets('usehtml 按钮渲染为可点击文本并回传 onclick JS', (tester) async {
      String? tapped;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HtmlView(
              data: '<p><button>点我@onclick:java.ajax("https://a.com")</button></p>',
              onTapLink: (url) => tapped = url,
            ),
          ),
        ),
      );
      expect(find.textContaining('点我', findRichText: true), findsOneWidget);

      final text = tester.widget<Text>(
        find.byWidgetPredicate(
          (w) => w is Text && (w.textSpan?.toPlainText() ?? '').contains('点我'),
        ),
      );
      final buttonSpan = _findSpanWithRecognizer(text.textSpan!);
      expect(buttonSpan, isNotNull, reason: '按钮应带 TapGestureRecognizer');
      (buttonSpan!.recognizer! as TapGestureRecognizer).onTap!();
      expect(tapped, startsWith('legado-button:'));
      expect(Uri.decodeComponent(tapped!), contains('java.ajax'));
    });
  });
}
