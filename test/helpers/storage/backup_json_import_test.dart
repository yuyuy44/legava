import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/storage/backup_json.dart'
    show isBackupFileName, isBackupJsonFileName;
import 'package:legava/helpers/storage/backup.dart';

void main() {
  test('备份清单中的 JSON 均被识别为单份备份', () {
    for (final name in [
      'bookshelf.json',
      'bookmark.json',
      'highlight.json',
      'highlightRule.json',
      'bookGroup.json',
      'bookSource.json',
      'rssSources.json',
      'replaceRule.json',
      'autoTask.json',
      'readRecord.json',
      'themeConfig.json',
      'readConfig.json',
      'shareReadConfig.json',
      'BOOKSHELF.JSON',
    ]) {
      expect(isBackupJsonFileName(name), isTrue, reason: name);
      expect(isBackupFileName(name), isTrue, reason: name);
    }
    for (final name in ['config.xml', 'videoConfig.xml', 'CONFIG.XML']) {
      expect(isBackupFileName(name), isTrue, reason: name);
      expect(isBackupJsonFileName(name), isFalse, reason: name);
    }
    expect(isBackupFileName('backup.zip'), isFalse);
    expect(isBackupJsonFileName('unknown.json'), isFalse);
  });

  test('识别名单与 Backup.backupFileNames 同源', () {
    final jsonNames = Backup.backupFileNames
        .where((n) => n.toLowerCase().endsWith('.json'))
        .toList();
    expect(jsonNames.isNotEmpty, isTrue);
    for (final name in jsonNames) {
      expect(isBackupJsonFileName(name), isTrue, reason: name);
    }
  });

  test('分享导入与内部文件管理都把备份 JSON 路由到恢复', () {
    final shared = File('lib/ui/association/shared_files_activity.dart')
        .readAsStringSync();
    expect(shared.contains('isBackupFileName(name)'), isTrue);
    expect(shared.contains("AppI18n.t('restore_backup')"), isTrue);
    expect(shared.contains("type: 'backup'"), isTrue);

    final assoc = File('lib/ui/association/file_association_activity.dart')
        .readAsStringSync();
    expect(assoc.contains('isBackupFileName(fileName)'), isTrue);
    expect(assoc.contains("_showImportDialog('backup', displayPath)"), isTrue);

    final restore = File('lib/helpers/storage/restore.dart').readAsStringSync();
    expect(restore.contains('_stageSingleBackupFile('), isTrue);
    expect(restore.contains('isBackupFileName(name)'), isTrue);
  });
}
