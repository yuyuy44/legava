import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 书源模块六维度审查批次A：preference 常量 / i18n / 菜单入口 / Web API
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('11 个书源 preference 常量已定义且 app_config 用常量替代字面量', () {
    final keys = [
      'showSourceCheckStatus',
      'showSourceBookshelfCount',
      'blockSourceNavigation',
      'changeSourceSortRespondTime',
      'changeSourceWordCountFilterMode',
      'changeSourceWordCountFilterMin',
      'changeSourceWordCountFilterMax',
      'importShowComment',
      'importRememberGroup',
      'importLastGroup',
      'importLastGroupAdd',
    ];
    final prefer = read('lib/constants/prefer_key.dart');
    final config = read('lib/helpers/config/app_config.dart');
    for (final key in keys) {
      expect(prefer.contains("'$key'"), isTrue, reason: 'PreferKey.$key');
      expect(config.contains('PreferKey.$key'), isTrue, reason: 'app_config $key');
    }
  });

  test('新增 4 个 i18n key 在 8 语言齐备，中文对齐上游', () {
    const locales = ['zh', 'en', 'zh_TW', 'zh_HK', 'ja', 'pt', 'es', 'vi'];
    const keys = [
      'clear_login_info',
      'replace_source_on_import',
      'show_source_replacement',
      'change_source_relative_word_count_unavailable',
    ];
    for (final locale in locales) {
      final data = jsonDecode(
        File('assets/i18n/$locale.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      for (final key in keys) {
        expect(data[key], isA<String>(), reason: '$locale/$key');
        expect((data[key] as String).isNotEmpty, isTrue);
      }
    }
    final zh = jsonDecode(
      File('assets/i18n/zh.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    expect(zh['clear_login_info'], '清除登录信息');
    expect(zh['replace_source_on_import'], '导入时自动替换书源');
  });

  test('书源编辑页与登录弹窗补齐日志/清除登录信息入口', () {
    final edit = read('lib/ui/book/source/edit/book_source_edit_activity.dart');
    expect(edit.contains("value: 'log'"), isTrue);
    expect(edit.contains("case 'log':"), isTrue);
    expect(edit.contains('AppLogDialog()'), isTrue);

    for (final path in [
      'lib/ui/login/source_login_dialog.dart',
      'lib/ui/login/source_login_v2_dialog.dart',
    ]) {
      final src = read(path);
      expect(src.contains("value: 'clear_login_info'"), isTrue, reason: path);
      expect(src.contains("case 'clear_login_info':"), isTrue, reason: path);
      expect(src.contains('.removeLoginInfo();'), isTrue, reason: path);
    }
  });

  test('导入书源补齐 3 个替换相关菜单入口', () {
    final src = read('lib/ui/association/import_book_source_dialog.dart');
    for (final value in [
      'effective_replaces',
      'manual_replace',
      'replace_rule_manage',
    ]) {
      expect(src.contains("value: '$value'"), isTrue, reason: value);
      expect(src.contains("case '$value':"), isTrue, reason: value);
    }
    // 硬编码中文已被 i18n key 替代
    expect(src.contains("const Text('使用源替换')"), isFalse);
    expect(src.contains("Text('replace_source_on_import'.getString(context))"), isTrue);
  });

  test('Web Service 接入 5 个书源校验/管理路由', () {
    final src = read('lib/services/web_service.dart');
    for (final route in [
      '/startBookSourceCheck',
      '/stopBookSourceCheck',
      '/getBookSourcesForManagement',
      '/getBookSourceCheckStates',
      '/getJsSourceApiTokenRequired',
    ]) {
      expect(src.contains("case '$route':"), isTrue, reason: route);
    }
  });
}
