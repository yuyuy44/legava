import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// P1-D 护栏：highlight 批量操作 + 本地文件导入
void main() {
  test('ViewModel 有批量启用/删除方法', () {
    final src = File('lib/ui/highlight/highlight_rule_view_model.dart')
        .readAsStringSync();
    expect(src.contains('setEnabledBatch('), isTrue);
    expect(src.contains('deleteBatch('), isTrue);
    expect(src.contains('_dao.deleteRule(rule)'), isTrue);
  });

  test('页面有多选操作栏与文件导入', () {
    final src = File('lib/ui/highlight/highlight_rule_page.dart')
        .readAsStringSync();
    expect(src.contains('_isSelectionMode'), isTrue);
    expect(src.contains('_buildSelectActionBar()'), isTrue);
    // 批量菜单 5 项
    for (final v in ['enable', 'disable', 'top', 'bottom', 'delete']) {
      expect(src.contains("value: '$v'"), isTrue, reason: '缺批量项 $v');
    }
    // 长按进入多选 + Checkbox
    expect(src.contains('onLongPress:'), isTrue);
    expect(src.contains('? Checkbox('), isTrue);

    // 本地文件导入：先选 json 再传 initialText
    expect(src.contains('Future<void> _importFromFile()'), isTrue);
    expect(src.contains("extensions: ['json']"), isTrue);
    expect(
      src.contains('ImportHighlightRuleDialog(initialText: text)'),
      isTrue,
    );
  });
}
