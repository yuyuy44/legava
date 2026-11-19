import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 备份恢复/导入导出模块六维度审查护栏
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('3 个备份 preference 常量齐备且无裸字面量', () {
    final prefer = read('lib/constants/prefer_key.dart');
    final config = read('lib/helpers/config/app_config.dart');
    for (final key in [
      'backupContent',
      'webDavBackupKeepCount',
      'webDavBookAutoUpload',
    ]) {
      expect(prefer.contains("'$key'"), isTrue, reason: key);
      expect(config.contains("'$key'"), isFalse, reason: key);
    }
    expect(config.contains('PreferKey.webDavBackupKeepCount'), isTrue);
    expect(config.contains('PreferKey.webDavBookAutoUpload'), isTrue);
  });

  test('ZIP 解压有路径穿越防护（Zip Slip）', () {
    final src = read('lib/helpers/storage/restore.dart');
    final start = src.indexOf('static String? _safeArchiveEntryPath(');
    final body = src.substring(start, start + 700);
    expect(body.contains('A-Za-z'), isTrue, reason: 'Windows盘符');
    expect(body.contains('path.normalize('), isTrue);
    expect(body.contains("path.separator"), isTrue, reason: '目录前缀边界');
    // 不再直接裸拼 file.name
    expect(src.contains("final filename = '\$destDir/\${file.name}'"), isFalse);
  });

  test('LAN 恢复前保护性备份不上传 WebDAV、不带 Cookie', () {
    final src = read('lib/ui/config/lan_backup_dialog.dart');
    expect(src.contains('Backup.backupLocked(lanTransfer: true)'), isTrue);
  });

  test('RSS 批量查询按 900 分块，避开 SQLite 变量上限', () {
    final src = read('lib/data/dao/rss_source_dao.dart');
    final start = src.indexOf('_queryChunkSize =');
    expect(src.substring(start, start + 900).contains('sublist(start, end)'), isTrue);
    expect(src.substring(start, start + 900).contains('for (var start = 0'), isTrue);
  });

  test('LAN 二维码页有会话有效期提示', () {
    final src = read('lib/ui/config/lan_backup_dialog.dart');
    expect(src.contains("AppI18n.t('lan_backup_waiting')"), isTrue);
  });

  test('恢复封面结果用专门文案而非通用保存文案', () {
    final src = read('lib/ui/book/manage/bookshelf_manage_activity.dart');
    expect(src.contains('I18nFmt.restoreNetworkCoverResult(count)'), isTrue);
    expect(src.contains('I18nFmt.restoreSourceCoverResult(count)'), isTrue);
    final start = src.indexOf('_confirmRestoreCovers(');
    final body = src.substring(start, start + 1500);
    expect(body.contains("AppI18n.tFormat('save_cover_result'"), isFalse);
  });

  test('WebDAV 删除失败与同名覆盖有专门提示', () {
    final vm = read('lib/ui/book/manage/bookshelf_manage_view_model.dart');
    expect(vm.contains("AppI18n.t('delete_webdav_book_file_fail')"), isTrue);
    final parts = read('lib/ui/book/info/book_info_activity_parts.dart');
    expect(parts.contains("'webdav_book_exists_confirm'.getString"), isTrue);
  });

  test('阅读记录恢复完整合并：lastRead/封面/作者/时长与设备ID归一化', () {
    final src = read('lib/helpers/storage/restore.dart');
    final start = src.indexOf('static Future<void> _restoreReadRecords');
    final body = src.substring(start, start + 2200);
    for (final field in [
      'normalized.lastRead > existing.lastRead',
      'coverUrl:',
      'resolvedAuthor:',
      'readTime:',
      'record.copyWith(deviceId: deviceId)',
    ]) {
      expect(body.contains(field), isTrue, reason: field);
    }
    // 不再只比 readTime
    expect(body.contains('existingTime < record.readTime'), isFalse);
  });

  test('键盘辅助恢复前清空，避免本机独有条目残留', () {
    final src = read('lib/helpers/storage/restore.dart');
    final start = src.indexOf('static Future<void> _restoreKeyboardAssists');
    final body = src.substring(start, start + 500);
    expect(body.contains('appDb.keyboardAssistsDao.deleteAll()'), isTrue);
    final dao = read('lib/data/dao/keyboard_assists_dao.dart');
    expect(dao.contains('Future<int> deleteAll()'), isTrue);
  });

  test('8 个备份文案在 8 语言齐备', () {
    const keys = [
      'lan_backup_waiting',
      'restore_network_cover_result',
      'restore_source_cover_result',
      'delete_webdav_book_file',
      'delete_webdav_book_file_fail',
      'webdav_book_exists_confirm',
      'upload_imported_book_to_webdav',
      'webdav_book_auto_upload_s',
    ];
    for (final locale in ['zh', 'zh_TW', 'zh_HK', 'en', 'es', 'ja', 'pt', 'vi']) {
      final data = jsonDecode(
        File('assets/i18n/$locale.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      for (final key in keys) {
        expect(data[key], isA<String>(), reason: '$locale/$key');
      }
    }
  });
}
