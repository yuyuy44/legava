import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 探索结论落地 P2：分片保护、批注严格校验、输入防抖、预览防抖
void main() {
  test('替换规则按 id 查询有分片保护', () {
    final src = File('lib/data/dao/replace_rule_dao.dart').readAsStringSync();
    expect(src.contains('_queryChunkSize = 900'), isTrue);
    final m = src.substring(
      src.indexOf('Future<List<rr.ReplaceRule>> findByIds'),
    );
    expect(m.contains('for (var start = 0;'), isTrue);
    expect(m.contains('t.id.isIn(chunk)'), isTrue);
  });

  test('批注导入支持裸数组并严格校验', () {
    final src = File('lib/helpers/highlight/highlight_rule_merge.dart')
        .readAsStringSync();
    final m = src.substring(
      src.indexOf('List<HighlightRule> parseHighlightRuleFile'),
    );
    expect(m.contains('decoded is List'), isTrue);
    for (final key in ['pattern', 'style', 'uuid']) {
      expect(m.contains("'$key'"), isTrue, reason: '缺必填校验 $key');
    }
    expect(m.contains("containsKey('replacement')"), isTrue);
    // type 必须在原始 JSON 里显式存在
    expect(
      m.contains("decoded['type'] != HighlightRuleFile.typeValue"),
      isTrue,
    );
  });

  test('登录带 action 的输入框有 600ms 防抖', () {
    final src = File('lib/ui/login/source_login_dialog.dart')
        .readAsStringSync();
    expect(src.contains('_actionDebounceTimers'), isTrue);
    expect(src.contains('Duration(milliseconds: 600)'), isTrue);
    expect(
      src.contains('_handleButtonClick(rowUi, loginUi ?? const [])'),
      isTrue,
    );
    // 两处 TextField 都接了 onChanged
    expect(
      'rowUi.action != null && rowUi.action!.isNotEmpty'.allMatches(src).length,
      greaterThanOrEqualTo(2),
    );
  });

  test('替换预览输入有 250ms 防抖', () {
    final src = File('lib/ui/replace/edit/replace_preview_dialog.dart')
        .readAsStringSync();
    expect(src.contains('Timer? _debounceTimer'), isTrue);
    expect(src.contains('Duration(milliseconds: 250)'), isTrue);
    expect(src.contains('_debounceTimer?.cancel()'), isTrue);
  });
}
