import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/storage/backup_config.dart';

/// 阅读记录封面备份/还原（对应上游 BackupMedia.readRecordCovers）
void main() {
  String read(String path) => File(path).readAsStringSync();
  const fileName = 'readRecordCovers.json';

  test('封面快照文件在白名单且归入历史内容组', () {
    final backup = read('lib/helpers/storage/backup.dart');
    expect(backup.contains("'$fileName'"), isTrue);
    expect(backup.contains('_writeCoverSnapshots(bp)'), isTrue);

    expect(BackupConfig.contentKeyOfFile(fileName), BackupConfig.contentHistory);
  });

  test('导出只处理内容寻址的 *.cover，跳过临时文件', () {
    final src = read('lib/helpers/storage/backup.dart');
    final start = src.indexOf('static Future<void> _writeCoverSnapshots(');
    final body = src.substring(start, start + 1600);
    expect(body.contains("endsWith('.cover')"), isTrue);
    expect(body.contains('base64Encode('), isTrue);
  });

  test('恢复校验文件名格式防伪造路径', () {
    final src = read('lib/helpers/storage/restore.dart');
    final start = src.indexOf('static Future<void> _restoreCoverSnapshots(');
    final body = src.substring(start, start + 1200);
    // 只允许 hex + .cover（MD5 内容寻址）
    expect(body.contains(r'^[0-9a-fA-F]+\.cover$'), isTrue);
    expect(body.contains('base64Decode('), isTrue);
    expect(src.contains('_restoreCoverSnapshots(path)'), isTrue);
  });

  test('封面缓存目录为内容寻址（MD5），跨端一致', () {
    final src = read('lib/services/read_record_cover_cache.dart');
    expect(src.contains("directory = 'readRecordCovers'"), isTrue);
    expect(src.contains('MD5Utils'), isTrue);
  });
}
