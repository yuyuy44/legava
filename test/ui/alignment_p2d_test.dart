import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// P2-D 护栏：登录确认/日志、autoTask 复制粘贴、规则分享
void main() {
  test('v1 清除登录信息有确认且同时清 header', () {
    final src = File('lib/ui/login/source_login_dialog.dart')
        .readAsStringSync();
    final m = src.substring(src.indexOf("case 'clear_login_info':"));
    final end = m.indexOf('case ', 6);
    final clear = end > 0 ? m.substring(0, end) : m;
    expect(clear.contains('sure_del'), isTrue);
    expect(clear.contains('removeLoginInfo()'), isTrue);
    expect(clear.contains('removeLoginHeader()'), isTrue);
  });

  test('v2 日志菜单打开 AppLogDialog', () {
    final src = File('lib/ui/login/source_login_v2_dialog.dart')
        .readAsStringSync();
    final m = src.substring(src.indexOf("case 'log':"));
    expect(m.contains('AppLogDialog()'), isTrue);
  });

  test('autoTask 编辑页有复制/粘贴规则', () {
    final src = File('lib/ui/auto_task/auto_task_edit_page.dart')
        .readAsStringSync();
    expect(src.contains('Future<void> _copyRule()'), isTrue);
    expect(src.contains('Future<void> _pasteRule()'), isTrue);
    expect(src.contains('AutoTask.exportJson('), isTrue);
    expect(src.contains('AutoTaskRule.fromJson('), isTrue);
    expect(src.contains("value: 'copy'"), isTrue);
    expect(src.contains("value: 'paste'"), isTrue);
    // 保存与复制共用同一草稿构造
    expect(src.contains('AutoTaskRule _buildDraftRule()'), isTrue);
    expect(src.contains('final rule = _buildDraftRule();'), isTrue);
  });

  test('replace / highlight 有分享选中规则', () {
    for (final path in [
      'lib/ui/replace/replace_rule_activity.dart',
      'lib/ui/highlight/highlight_rule_page.dart',
    ]) {
      final src = File(path).readAsStringSync();
      expect(
        src.contains("value: 'share_selection'") ||
            src.contains("value: 'share'"),
        isTrue,
        reason: '$path 缺分享菜单',
      );
      expect(
        src.contains('SharePlus.instance.share('),
        isTrue,
        reason: '$path 未接分享',
      );
    }
  });
}
