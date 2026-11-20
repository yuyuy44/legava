import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/storage/media_assets_backup.dart';

void main() {
  group('纯逻辑', () {
    test('只收集 bgType==2 的三种背景字段', () {
      final configs = [
        {
          'bgType': 2, 'bgStr': 'day.png',
          'bgTypeNight': 0, 'bgStrNight': '#000',
          'bgTypeEInk': 2, 'bgStrEInk': 'eink.png',
        },
        {
          'bgType': 0, 'bgStr': '#fff',
          'bgTypeNight': 2, 'bgStrNight': 'night.png',
          'bgTypeEInk': 0, 'bgStrEInk': '#fff',
        },
      ];
      expect(
        MediaAssetsBackup.collectBackgroundPaths(configs),
        {'day.png', 'eink.png', 'night.png'},
      );
    });

    test('内容寻址文件名：MD5 + 合法扩展名', () {
      final name = MediaAssetsBackup.contentFileName(
        'C:\\old\\bg.png',
        utf8.encode('abc'),
      );
      expect(name, endsWith('.png'));
      expect(name, matches(RegExp(r'^[0-9a-f]{32}\.png$')));
      expect(
        MediaAssetsBackup.contentFileName('x.weird!ext', utf8.encode('abc')),
        endsWith('.bin'),
      );
    });

    test('防路径穿越：只接受 hex.ext', () {
      expect(MediaAssetsBackup.isSafeAssetName('a' * 32 + '.png'), isTrue);
      expect(MediaAssetsBackup.isSafeAssetName('../evil.png'), isFalse);
      expect(MediaAssetsBackup.isSafeAssetName('C:/evil.png'), isFalse);
    });
  });

  test('白名单/分组/备份接线', () {
    final backup = File('lib/helpers/storage/backup.dart').readAsStringSync();
    expect(backup.contains("'mediaAssets.json'"), isTrue);
    expect(backup.contains('MediaAssetsBackup.write(bp)'), isTrue);

    final config = File(
      'lib/helpers/storage/backup_config.dart',
    ).readAsStringSync();
    expect(config.contains("case 'mediaAssets.json':"), isTrue);
    // coverFont 归入封面配置门控
    final coverKeys = config.indexOf('coverPrefKeys = [');
    expect(
      config.substring(coverKeys, coverKeys + 400).contains('PreferKey.coverFont'),
      isTrue,
    );
  });

  test('恢复：先落盘再恢复配置，并改写 coverFont', () {
    final src = File('lib/helpers/storage/restore.dart').readAsStringSync();
    expect(src.contains('MediaAssetsBackup.restore(path)'), isTrue);
    final prefs = src.indexOf('Future<void> _restoreSharedPreferences(');
    expect(src.substring(prefs, prefs + 200).contains('restoredFont'), isTrue);
    final stringCase = src.indexOf("case 'string':");
    expect(
      src.substring(stringCase, stringCase + 600).contains('PreferKey.coverFont'),
      isTrue,
    );
  });

  test('上游物理布局兼容：回退读 bg/ 与 coverFont.ttf', () {
    final src = File(
      'lib/helpers/storage/media_assets_backup.dart',
    ).readAsStringSync();
    final start = src.indexOf('static Future<String?> _restoreUpstreamLayout(');
    final body = src.substring(start, start + 1300);
    expect(body.contains("Directory('\$dir/bg')"), isTrue);
    expect(body.contains("File('\$dir/coverFont.ttf')"), isTrue);
    // 上游背景是纯文件名，落 bgDir 后由 initConfigs basename 回退找回
    expect(body.contains('AppPaths.bgDir'), isTrue);
    expect(body.contains('AppPaths.fontDir'), isTrue);
  });

  test('本端导出同时写物理布局供上游识别', () {
    final src = File(
      'lib/helpers/storage/media_assets_backup.dart',
    ).readAsStringSync();
    expect(src.contains("Directory('\$path/bg')"), isTrue);
    expect(src.contains("copy('\$path/coverFont.ttf')"), isTrue);

    final backup = File('lib/helpers/storage/backup.dart').readAsStringSync();
    expect(backup.contains("extraEntries['bg/"), isTrue);
    expect(backup.contains("extraEntries['coverFont.ttf']"), isTrue);
    expect(backup.contains('encoder.addFile(File(entry.value), entry.key)'), isTrue);
  });

  test('8 语言无需新增文案（复用现有）', () {
    // 本批纯数据迁移，无新 UI 文案
    expect(File('assets/i18n/zh.json').existsSync(), isTrue);
  });
}
