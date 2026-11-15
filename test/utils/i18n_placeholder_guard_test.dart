import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/utils/app_i18n.dart';

/// 含 %s 的模板必须先格式化再显示；本测试把这条约定变成可执行的护栏。
void main() {
  const locales = ['zh', 'zh_TW', 'zh_HK', 'en', 'ja', 'pt', 'es', 'vi'];

  Map<String, dynamic> strings(String locale) => jsonDecode(
    File('assets/i18n/$locale.json').readAsStringSync(),
  ) as Map<String, dynamic>;

  int placeholderCount(String? value) =>
      value == null ? 0 : '%s'.allMatches(value).length;

  Set<String> templateKeys() {
    final keys = <String>{};
    for (final locale in locales) {
      strings(locale).forEach((key, value) {
        if (value is String && value.contains('%s')) keys.add(key);
      });
    }
    return keys;
  }

  // 上游部分译文不带参数，属已知翻译差异；新出现的不一致必须人工确认。
  const knownInconsistent = <String>{
    'audio_play_timed_arg',
    'auto_task_notify_content',
    'auto_task_delete_confirm',
    'cache_get_content_failed_arg',
    'cache_source_not_found_arg',
    'error_msg',
    'export_get_book_error_arg',
    'export_get_chapter_content_failed_arg',
    'export_unsupported_format_arg',
    'login_ui_v2_action_error',
    'read_aloud_playing_timer_arg',
    'web_book_import_not_implemented_arg',
    'web_book_source_not_exists_arg',
    'web_cover_file_not_exist_arg',
    'web_debug_error_arg',
    'web_image_not_exist_arg',
    'web_json_serialize_error_arg',
    'web_replace_failed_arg',
    'web_request_format_error_arg',
    'web_rss_source_not_exists_arg',
  };

  test('8 语言占位符差异只限已登记的历史译文', () {
    final all = <String, List<int>>{};
    for (final locale in locales) {
      strings(locale).forEach((key, value) {
        if (value is! String) return;
        all.putIfAbsent(key, () => <int>[]).add(placeholderCount(value));
      });
    }
    final inconsistent = all.entries
        .where(
          (entry) =>
              entry.value.any((count) => count > 0) &&
              entry.value.toSet().length > 1,
        )
        .map((entry) => entry.key)
        .toList();
    expect(
      inconsistent.every(knownInconsistent.contains),
      isTrue,
      reason: '新增占位符不一致的译文：'
          '${inconsistent.where((k) => !knownInconsistent.contains(k)).toList()}',
    );
  });

  test('译文无占位符时多余参数被安全忽略', () {
    expect(AppI18n.format('Delete this task?', ['任务']), 'Delete this task?');
    expect(AppI18n.format('登录 %s', ['测试源']), '登录 测试源');
    expect(AppI18n.format(r'%1$s / %2$s', ['甲', '乙']), '甲 / 乙');
  });

  test('多占位符模板不得用 replaceAll 填成同一个值', () {
    final multi = <String>{
      for (final entry in strings('zh').entries)
        if (entry.value is String && placeholderCount(entry.value as String) >= 2)
          entry.key,
    };
    expect(multi.length, greaterThan(0));
    final ref = RegExp(r"AppI18n\.t(?:Format)?\('([a-z0-9_]+)'");
    final offenders = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final path = entity.path.replaceAll(r'\', '/');
      if (path.endsWith('.g.dart')) continue;
      final lines = entity.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        for (final match in ref.allMatches(lines[i])) {
          final key = match.group(1);
          if (key == null || !multi.contains(key)) continue;
          final tail = <String>[
            lines[i].substring(match.end),
            ...lines.skip(i + 1).take(2),
          ].join('\n');
          if (tail.contains("replaceAll('%s'")) {
            offenders.add('$path:${i + 1} $key');
          }
        }
      }
    }
    expect(offenders, isEmpty, reason: '多参数应走 tFormat：$offenders');
  });

  test('lib/ 中不存在未格式化的占位符模板调用', () {
    final templates = templateKeys();
    // 模板作为参数跨函数传递，格式化发生在消费方，静态扫描看不到。
    const exempt = <String, String>{
      'intro_format': 'SearchBook.trimIntro 接收模板后 replaceAll',
      'intro_show': '作为 introFormat 参数传入 trimIntro',
    };
    final ref = RegExp(
      r"AppI18n\.t\('([a-z0-9_]+)'\)|'([a-z0-9_]+)'\.getString\(context\)",
    );
    final offenders = <String>[];
    var scanned = 0;
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final path = entity.path.replaceAll(r'\', '/');
      if (path.endsWith('.g.dart') || path.endsWith('.freezed.dart')) continue;
      scanned++;
      final lines = entity.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        for (final match in ref.allMatches(lines[i])) {
          final key = match.group(1) ?? match.group(2);
          if (key == null || !templates.contains(key) || exempt.containsKey(key)) {
            continue;
          }
          final tail = <String>[
            lines[i].substring(match.end),
            ...lines.skip(i + 1).take(2),
          ].join('\n');
          if (tail.contains("replaceAll('%s'") ||
              tail.contains('AppI18n.format(')) {
            continue;
          }
          offenders.add('$path:${i + 1} $key');
        }
      }
    }
    expect(scanned, greaterThan(100), reason: '扫描路径失效会假绿');
    expect(
      ref.firstMatch("Text(AppI18n.t('login_source'))")?.group(1),
      'login_source',
      reason: '正则失效会让裸用检测假绿',
    );
    expect(
      ref.firstMatch("Text('login_source'.getString(context))")?.group(2),
      'login_source',
    );
    expect(offenders, isEmpty, reason: '应改用 AppI18n.tFormat：$offenders');
  });

  test('豁免清单里的模板确实在消费方被格式化', () {
    final src = File('lib/data/entities/search_book.dart').readAsStringSync();
    expect(src.contains("replaceAll('%s', trimmedIntro)"), isTrue);
  });
}
