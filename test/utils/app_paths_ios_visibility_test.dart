import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('启动迁移显式创建根目录与 import 子目录', () {
    final src = File('lib/utils/app_paths.dart').readAsStringSync();
    final start = src.indexOf('static Future<void> migrateLegacyLayout()');
    final end = src.indexOf(
      'static Future<void> _migrateLegacyCovers()',
      start,
    );
    final body = src.substring(start, end);
    expect(
      body.contains('await Directory(target).create(recursive: true)'),
      isTrue,
    );
    expect(body.contains("await ensureSub('import')"), isTrue);
  });

  test('iOS 文件共享声明与空态路径提示齐备', () {
    final plist = File('ios/Runner/Info.plist').readAsStringSync();
    expect(plist.contains('<key>UIFileSharingEnabled</key>'), isTrue);
    expect(plist.contains('<string>新阅</string>'), isTrue);
    final empty = File('lib/ui/file/file_manage_activity.dart')
        .readAsStringSync();
    expect(empty.contains("AppI18n.t('ios_files_app_hint')"), isTrue);
    final zh = File('assets/i18n/zh.json').readAsStringSync();
    expect(zh.contains('"ios_files_app_hint"'), isTrue);
    expect(zh.contains('TrollStore'), isTrue);
    final manage = File('lib/ui/file/file_manage_activity.dart')
        .readAsStringSync();
    expect(manage.contains("value: 'export_to_files'"), isTrue);
    expect(manage.contains('ShareParams(files:'), isTrue);
    expect(zh.contains('"export_to_files"'), isTrue);
  });
}
