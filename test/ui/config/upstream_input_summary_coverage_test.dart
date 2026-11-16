import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 上游「输入型设置项」的 summary 覆盖率护栏
///
/// 背景：上游 `EditTextPreference` 是 **title + summary** 两个字段，本端
/// `ListTile` 是 title + subtitle。移植时容易只抄 title，把 subtitle 拿去
/// 显示「当前值」，于是「0 表示不清理」这类边界说明就丢了——
/// `backup_keep_count` 就是这样漏掉的，而 key 齐备性 / 占位符护栏全绿。
///
/// 上游 7 个输入项里 5 个有 summary：
/// - `web_dav_url` / `account` / `password`：summary 是「输入你的 xxx」，
///   与本端 hint + 当前值显示等价，不算缺失；
/// - `webDavBackupKeepCount`：summary 说明 0/1 语义 → 必须有；
/// - `jsSourceApiToken`：summary 说明用途 → 必须有
///   （本端键名为 `web_service_token*`，不是 `js_source_api_token*`）。
void main() {
  const langs = ['zh', 'en', 'zh_TW', 'zh_HK', 'ja', 'pt', 'es', 'vi'];

  String read(String path) => File(path).readAsStringSync();
  Map<String, dynamic> loadLang(String lang) =>
      jsonDecode(read('assets/i18n/$lang.json')) as Map<String, dynamic>;

  /// 设置项文件 → 必须引用的说明文案键
  const required = <String, List<String>>{
    'lib/ui/config/backup_config_fragment.dart': ['backup_keep_count_summary'],
    'lib/ui/config/other_config_fragment.dart': [
      'web_service_token_summary',
      'web_service_token_configured',
      'web_service_token_required_summary',
    ],
  };

  test('上游有语义说明 summary 的输入项，本端都引用了对应文案键', () {
    for (final entry in required.entries) {
      final source = read(entry.key);
      for (final key in entry.value) {
        expect(
          source.contains("'$key'"),
          isTrue,
          reason: '${entry.key} 应引用 $key（上游 summary 的语义说明）',
        );
      }
    }
  });

  test('这些说明文案 8 语言齐备且非空', () {
    final keys = required.values.expand((e) => e).toList(growable: false);
    for (final lang in langs) {
      final json = loadLang(lang);
      for (final key in keys) {
        final value = json[key];
        expect(value, isA<String>(), reason: '$lang 缺少 $key');
        expect(
          (value as String).trim(),
          isNotEmpty,
          reason: '$lang 的 $key 为空文案',
        );
      }
    }
  });
}
