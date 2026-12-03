import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 定时任务编辑页必须能编辑上游全部字段，避免导入的规则再保存时丢字段。
void main() {
  test('编辑页含 4 个上游字段的控制器、UI 与保存映射', () {
    final src = File('lib/ui/auto_task/auto_task_edit_page.dart')
        .readAsStringSync();

    // 控制器
    for (final c in [
      '_headerController',
      '_jsLibController',
      '_concurrentRateController',
      '_enabledCookieJar',
    ]) {
      expect(src.contains(c), isTrue, reason: '缺少 $c');
    }
    // initState 回填
    expect(src.contains('_headerController.text = task?.header'), isTrue);
    expect(src.contains('_enabledCookieJar = task?.enabledCookieJar'), isTrue);
    // 保存映射（缺任一项都会导致导入的规则编辑后丢字段）
    // 保存映射已抽到 _buildDraftRule（保存/复制共用）
    final save = src.substring(src.indexOf('AutoTaskRule _buildDraftRule()'));
    for (final k in [
      'header: _emptyToNull(_headerController.text)',
      'jsLib: _emptyToNull(_jsLibController.text)',
      'concurrentRate: _emptyToNull(_concurrentRateController.text)',
      'enabledCookieJar: _enabledCookieJar',
    ]) {
      expect(save.contains(k), isTrue, reason: '_save 缺少 $k');
    }
    // 脏检查
    final dirty = src.substring(src.indexOf('bool _hasUnsavedChanges()'));
    expect(dirty.contains('_headerController.text != (task?.header'), isTrue);
  });

  test('8 语言均有新增字段文案', () {
    for (final lang in ['zh', 'zh_TW', 'zh_HK', 'en', 'ja', 'pt', 'es', 'vi']) {
      final s = File('assets/i18n/$lang.json').readAsStringSync();
      for (final key in [
        'auto_task_advanced',
        'auto_task_header',
        'auto_task_js_lib',
        'auto_task_concurrent_rate',
        'auto_task_cookie_jar',
      ]) {
        expect(s.contains('"$key"'), isTrue, reason: '$lang 缺少 $key');
      }
    }
  });
}
