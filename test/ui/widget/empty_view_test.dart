import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/ui/widget/empty_view.dart';

/// 统一空态组件：文案必须居中（窄屏折行时尤其重要）
void main() {
  Future<void> pump(WidgetTester tester, Widget child, {double width = 320}) {
    return tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(width: width, height: 400, child: child),
          ),
        ),
      ),
    );
  }

  testWidgets('文案使用 TextAlign.center', (tester) async {
    await pump(
      tester,
      const EmptyView(icon: Icons.book, text: '书架还空着，先去搜索书籍或从发现里添加吧！'),
    );

    final text = tester.widget<Text>(find.text('书架还空着，先去搜索书籍或从发现里添加吧！'));
    expect(text.textAlign, TextAlign.center);
  });

  testWidgets('长句折行后仍居中（宽度受限）', (tester) async {
    const message = '这是一段很长的空态说明文字，用来验证在窄屏上折行之后是否依然保持水平居中显示';
    await pump(tester, const EmptyView(text: message), width: 200);

    final textFinder = find.text(message);
    expect(textFinder, findsOneWidget);
    expect(tester.widget<Text>(textFinder).textAlign, TextAlign.center);

    // 外层 Center：整个块应位于可用区域水平中央
    final center = tester.getCenter(textFinder);
    final screenCenter = tester.getCenter(find.byType(Scaffold)).dx;
    expect((center.dx - screenCenter).abs(), lessThan(1.0));
  });

  testWidgets('无图标时不渲染 Icon', (tester) async {
    await pump(tester, const EmptyView(text: '没有数据'));
    expect(find.byType(Icon), findsNothing);
  });

  testWidgets('有图标时渲染图标并使用默认 outline 色', (tester) async {
    await pump(tester, const EmptyView(icon: Icons.book, text: '没有数据'));

    final icon = tester.widget<Icon>(find.byType(Icon));
    expect(icon.icon, Icons.book);
    final context = tester.element(find.byType(EmptyView));
    expect(icon.color, Theme.of(context).colorScheme.outline);
  });
}
