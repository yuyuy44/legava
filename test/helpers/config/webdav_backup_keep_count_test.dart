import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// WebDAV 备份保留份数：上游语义是「0 = 不清理（默认），1 = 只留最新」
///
/// 本端此前下限写成 1，填 0 被静默改成 1，用户以为不清理、实际会把历史
/// 备份删到只剩一份。这里把语义和护栏一起固定下来。
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('配置允许 0；默认保持 3（本端有意区别于上游的 0）', () {
    final config = read('lib/helpers/config/app_config.dart');
    expect(
      config.contains('prefs.getInt(PreferKey.webDavBackupKeepCount) ?? 3'),
      isTrue,
    );
    // 只在本配置的代码段内断言，避免其它数量配置的同名写法误伤
    final start = config.indexOf('webDavBackupKeepCount {');
    expect(start, greaterThan(0));
    final body = config.substring(start, start + 260);
    expect(body.contains('value < 0 ? 0 : value'), isTrue);
    expect(body.contains('value < 1 ? 1 : value'), isFalse);
  });

  test('清理前先判 0：skip(0) 会删光历史备份', () {
    final webdav = read('lib/helpers/app_webdav.dart');
    expect(webdav.contains('if (keepCount <= 0) return;'), isTrue);
    // 判空必须在 skip 之前
    final guard = webdav.indexOf('if (keepCount <= 0) return;');
    final skip = webdav.indexOf('.skip(keepCount > 1 ? keepCount - 1 : 0)');
    expect(guard, greaterThan(0));
    expect(skip, greaterThan(guard));
    // 上游 #1420：本次上传的文件必须先排除，PROPFIND 漏列新文件时
    // 才能按 keep-1 正确清理历史备份
    final filter = webdav.indexOf('name != currentFileName');
    expect(filter, greaterThan(guard));
    expect(filter, lessThan(skip));
  });

  test('设置项写明 0 的含义，避免再次疑惑', () {
    final fragment = read('lib/ui/config/backup_config_fragment.dart');
    expect(fragment.contains('backup_keep_count_summary'), isTrue);
    expect(fragment.contains("hint: '0'"), isTrue);

    final zh = read('assets/i18n/zh.json');
    expect(zh.contains('"backup_keep_count_summary"'), isTrue);
    expect(zh.contains('0 表示不清理'), isTrue);
    expect(zh.contains('1 表示只保留最新一份'), isTrue);
  });
}
