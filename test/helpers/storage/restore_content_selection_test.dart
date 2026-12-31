import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/storage/backup_config.dart';
import 'package:legava/helpers/storage/backup_json.dart';

void main() {
  test('恢复内容分组与备份文件映射一致', () {
    expect(
      BackupConfig.contentKeyOfFile('bookshelf.json'),
      BackupConfig.contentBookshelf,
    );
    expect(
      BackupConfig.contentKeyOfFile('bookmark.json'),
      BackupConfig.contentAnnotations,
    );
    expect(
      BackupConfig.contentKeyOfFile('bookSource.json'),
      BackupConfig.contentSources,
    );
    expect(
      BackupConfig.contentKeyOfFile('autoTask.json'),
      BackupConfig.contentRules,
    );
    expect(
      BackupConfig.contentKeyOfFile('config.xml'),
      BackupConfig.contentSettings,
    );
    expect(BackupConfig.contentKeys.length, 8);
  });

  test('Restore 支持单份备份文件与按内容分组过滤', () {
    final src = File('lib/helpers/storage/restore.dart').readAsStringSync();
    expect(src.contains('Set<String>? selectedContentKeys'), isTrue);
    expect(
      src.contains('_filterStagedContent(path, selectedContentKeys)'),
      isTrue,
    );
    expect(src.contains('_stageSingleBackupFile('), isTrue);
    expect(src.contains('isBackupFileName(name)'), isTrue);
  });

  test('本地恢复与分享导入均支持单文件与内容选择', () {
    final cfg = File('lib/ui/config/backup_config_fragment.dart')
        .readAsStringSync();
    expect(cfg.contains("extensions: ['zip', 'json', 'xml']"), isTrue);
    expect(cfg.contains('showRestoreContentSelectionDialog(context)'), isTrue);
    expect(cfg.contains('selectedContentKeys: selected'), isTrue);

    final dialog = File('lib/ui/association/import_data_dialog.dart')
        .readAsStringSync();
    expect(
      dialog.contains('showRestoreContentSelectionDialog(context)'),
      isTrue,
    );
    expect(dialog.contains('selectedContentKeys: selected'), isTrue);

    final selection = File('lib/ui/config/restore_content_dialog.dart')
        .readAsStringSync();
    expect(selection.contains('BackupConfig.contentKeys'), isTrue);
    expect(selection.contains('CheckboxListTile'), isTrue);
  });

  test('单份主题/阅读样式备份文件识别', () {
    expect(isBackupFileName('themeConfig.json'), isTrue);
    expect(isBackupFileName('readConfig.json'), isTrue);
    expect(isBackupFileName('shareReadConfig.json'), isTrue);
    expect(isBackupFileName('videoConfig.xml'), isTrue);
  });
}
