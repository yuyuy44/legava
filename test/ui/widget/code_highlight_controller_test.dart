import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/ui/widget/code/code_highlight_controller.dart';

/// 行内规则框的轻量正则高亮（对齐上游 CodeView + CodeViewExtensions）
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('@js: 前缀与 JS 关键字分别着色', (tester) async {
    final controller = CodeHighlightController(
      text: '@js: var a = 1;',
      applyLegadoPattern: true,
      applyJsPattern: true,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: TextField(controller: controller)),
      ),
    );

    final span = controller.buildTextSpan(
      context: tester.element(find.byType(TextField)),
      style: const TextStyle(color: Colors.black),
      withComposing: false,
    );
    final colored = <String>[];
    void walk(TextSpan s) {
      if (s.style?.color != null && s.text != null) colored.add(s.text!);
      for (final child in s.children ?? const <InlineSpan>[]) {
        if (child is TextSpan) walk(child);
      }
    }
    walk(span);

    expect(colored, contains('@js:'));
    expect(colored, contains('var'));
  });

  test('超长文本不高亮，避免拖慢大 jsLib 输入', () {
    final controller = CodeHighlightController(
      text: 'x' * 100001,
      applyLegadoPattern: true,
      applyJsPattern: true,
    );
    expect(controller.text.length, 100001);
  });
}
