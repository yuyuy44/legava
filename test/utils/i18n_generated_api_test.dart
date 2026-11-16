import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/generated/i18n_keys.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/utils/i18n_template_spec.dart';

/// 强类型模板 API 由 tool/generate_i18n_keys.dart 生成，本测试锁住
/// 生成结果与 8 语言 JSON 同步，并验证格式化行为。
void main() {
  const locales = ['zh', 'zh_TW', 'zh_HK', 'en', 'ja', 'pt', 'es', 'vi'];

  Map<String, dynamic> strings(String locale) =>
      jsonDecode(File('assets/i18n/$locale.json').readAsStringSync())
          as Map<String, dynamic>;

  Set<String> allKeys() {
    final keys = <String>{};
    for (final locale in locales) {
      keys.addAll(strings(locale).keys);
    }
    return keys;
  }

  int templateCount() {
    var count = 0;
    for (final key in allKeys()) {
      for (final locale in locales) {
        final value = strings(locale)[key];
        if (value is! String) continue;
        if (isI18nTemplate(value)) {
          count++;
          break;
        }
      }
    }
    return count;
  }

  test('生成文件的模板数与 JSON 一致', () {
    final generated = File('lib/generated/i18n_keys.dart').readAsStringSync();
    final match = RegExp(r'格式模板数：(\d+)').firstMatch(generated);
    expect(match, isNotNull, reason: '生成文件缺少模板数标记，请重新生成');
    expect(int.parse(match!.group(1)!), templateCount());
  });

  test('生成方法引用的 key 都存在', () {
    final generated = File('lib/generated/i18n_keys.dart').readAsStringSync();
    final keys = allKeys();
    final refs = RegExp(r"AppI18n\.tFormat\('([a-z0-9_]+)'")
        .allMatches(generated)
        .map((match) => match.group(1)!)
        .toSet();
    expect(refs.length, greaterThan(100));
    for (final key in refs) {
      expect(keys.contains(key), isTrue, reason: '生成方法引用了不存在的 key：$key');
    }
  });

  test('静态 key 的 tFormat 调用只剩已登记例外', () {
    // 这几处要么 8 语言占位符个数不一致（生成签名与调用参数不匹配），
    // 要么 key 本身不是格式模板，无法用 I18nFmt 表达。新增调用请迁到 I18nFmt。
    const allowed = <String>{
      'check_source_checking_progress_arg',
      'check_source_complete_summary_arg',
      'word_count_chapter_failed_arg',
      'change_source_progress',
      'download_status_format',
      'save_cover_result',
      'highlight_rule_edit_title',
      'share_passphrase_expired',
    };
    final ref = RegExp(r"AppI18n\.tFormat\('([a-z0-9_]+)'");
    final offenders = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      if (entity.path.replaceAll(r'\', '/').endsWith('app_i18n.dart')) continue;
      if (entity.path.replaceAll(r'\', '/').contains('/generated/')) continue;
      for (final match in ref.allMatches(entity.readAsStringSync())) {
        final key = match.group(1)!;
        if (!allowed.contains(key)) offenders.add('${entity.path}: $key');
      }
    }
    expect(offenders, isEmpty, reason: '新调用请用 I18nFmt：$offenders');
  });

  test('生成 API 与 tFormat 等价（含位置参数）', () {
    AppI18n.setStringsForTest(<String, String>{
      'login_source': '登录 %s',
      'add_loaded_books_result': '已添加 %1\$s 本，共 %2\$s 本',
    });
    expect(I18nFmt.loginSource('测试源'), '登录 测试源');
    expect(I18nFmt.addLoadedBooksResult('3', '10'), '已添加 3 本，共 10 本');
  });
}
