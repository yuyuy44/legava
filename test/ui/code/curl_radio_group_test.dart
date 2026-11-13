import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('cURL 对话框用 RadioGroup 管理选中，不再传弃用参数', () {
    final src = File(
      'lib/ui/code/curl_analyze_url_dialog.dart',
    ).readAsStringSync();
    expect(src.contains('RadioGroup<bool>('), isTrue);
    expect(src.contains('groupValue: _curlToAnalyze'), isTrue);
    expect(RegExp(r'RadioListTile<bool>\([\s\S]{0,220}?groupValue:')
            .hasMatch(src),
        isFalse);
  });

  testWidgets('RadioGroup 能驱动 material_ui 的 RadioListTile 切换',
      (tester) async {
    var value = true;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => RadioGroup<bool>(
              groupValue: value,
              onChanged: (next) => setState(() => value = next ?? value),
              child: const Row(
                children: [
                  Expanded(
                    child: RadioListTile<bool>(
                      value: true,
                      title: Text('curl'),
                    ),
                  ),
                  Expanded(
                    child: RadioListTile<bool>(
                      value: false,
                      title: Text('analyze_url'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    expect(value, isTrue);
    await tester.tap(find.text('analyze_url'));
    await tester.pumpAndSettle();
    expect(value, isFalse);
  });
}
