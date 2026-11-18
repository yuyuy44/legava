import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/config/read_book_config.dart';

/// 2026-10/11 上游对齐三项：
/// - #1418 导入书籍后自动上传 WebDav（此前只挂在无 UI 调用的 notifier 路径上）
/// - #1420 备份清理先排除本次文件再保留 keep-1 份
/// - #1395 恢复备份后，样式偏好就位才归一化下划线配置
void main() {
  String read(String path) => File(path).readAsStringSync();

  group('导入后自动上传 WebDav', () {
    test('统一入口挂在 LocalBookUtils.importFile 上，且 notifier 不重复实现', () {
      final source = read('lib/view_models/local_book.dart');
      final start = source.indexOf('static Future<Book> importFile(String filePath)');
      expect(start, greaterThan(0));
      final body = source.substring(start, start + 3400);
      expect(body.contains('unawaited(autoUploadToWebDav([book]))'), isTrue);
      // 上传实现只有一份，两处调用同一个静态入口
      expect(
        source.contains('static Future<void> autoUploadToWebDav('),
        isTrue,
      );
      expect(
        source.contains('LocalBookUtils.autoUploadToWebDav(importedBooks)'),
        isTrue,
      );
      expect(source.contains('_autoUploadToWebDav('), isFalse);
    });
  });

  group('WebDav 旧备份清理', () {
    test('先排除本次文件，再只保留 keep-1 份历史备份', () {
      final source = read('lib/helpers/app_webdav.dart');
      final start = source.indexOf('Future<void> _pruneOldBackups(');
      expect(start, greaterThan(0));
      final body = source.substring(start, start + 1500);
      // 顺序不能反：过滤 currentFileName 必须在 skip 之前
      final filter = body.indexOf('name != currentFileName');
      final skip = body.indexOf('.skip(keepCount > 1 ? keepCount - 1 : 0)');
      expect(filter, greaterThan(0));
      expect(skip, greaterThan(filter));
      // 旧算法直接 skip(keepCount)，这里必须已经不存在
      expect(body.contains('.skip(keepCount)'), isFalse);
    });

    test('备份列表过滤目录与非 zip', () {
      final source = read('lib/helpers/app_webdav.dart');
      final start = source.indexOf('Future<List<String>> getBackupNames()');
      final body = source.substring(start, start + 1200);
      expect(body.contains('!file.isDir'), isTrue);
      expect(body.contains("file.displayName.endsWith('.zip')"), isTrue);
    });
  });

  group('下划线配置归一化', () {
    test('选中样式的新版本配置会传播到所有样式', () {
      final configs = List.generate(5, (_) => Config());
      configs[2]
        ..underlineMode = 2
        ..underlineBodyEnabled = false
        ..underlineTitleEnabled = false
        ..underlineWidth = 3.5
        ..underlineDistance = 9
        ..underlineConfigVersion = 1;
      configs[0].underlineMode = 1;

      ReadBookConfig.normalizeUnderlineConfigs(configs, legacyIndex: 2);

      for (final config in configs) {
        expect(config.underlineMode, 2);
        expect(config.underlineBodyEnabled, isFalse);
        expect(config.underlineTitleEnabled, isFalse);
        expect(config.underlineWidth, 3.5);
        expect(config.underlineDistance, 9);
        expect(config.underlineConfigVersion, 1);
      }
    });

    test('优先取新版本配置，老版本配置项回落到默认值', () {
      final configs = List.generate(5, (_) => Config());
      configs[0]
        ..underlineMode = 1
        ..underlineColor = 0xFF112233
        ..underlineConfigVersion = 0;
      configs[3]
        ..underlineMode = 3
        ..underlineColorSet = true
        ..underlineColor = 0xFF445566
        ..underlineWidth = 7
        ..underlineDistance = 12
        ..underlineConfigVersion = 1;

      // legacyIndex=0 指向老版本配置，必须退到 configs[3] 的新版本
      ReadBookConfig.normalizeUnderlineConfigs(configs, legacyIndex: 0);

      expect(configs.first.underlineMode, 3);
      expect(configs.first.underlineColor, 0xFF445566);
      expect(configs.first.underlineColorSet, isTrue);
      expect(configs.first.underlineWidth, 7);
      expect(configs.first.underlineDistance, 12);
    });

    test('老配置没有新版本字段时，宽度/距离取上游默认值', () {
      final configs = List.generate(5, (_) => Config());
      configs[1]
        ..underlineMode = 4
        ..underlineConfigVersion = 0;

      ReadBookConfig.normalizeUnderlineConfigs(configs, legacyIndex: 1);

      for (final config in configs) {
        expect(config.underlineMode, 4);
        expect(config.underlineColor, 0);
        expect(config.underlineColorSet, isFalse);
        expect(config.underlineWidth, 1);
        expect(config.underlineDistance, 4);
        expect(config.underlineBodyEnabled, isTrue);
        expect(config.underlineTitleEnabled, isTrue);
      }
    });

    test('保存与共享配置初始化都会归一化；恢复流程延后归一化', () {
      final config = read('lib/helpers/config/read_book_config.dart');
      final save = config.indexOf('static Future<void> saveConfigList()');
      expect(
        config
            .substring(save - 100, save + 100)
            .contains('normalizeUnderlineConfig()'),
        isTrue,
      );
      expect(
        config.contains('static void normalizeUnderlineConfigAfterRestore()'),
        isTrue,
      );
      expect(config.contains('if (normalizeUnderline) normalizeUnderlineConfig();'), isTrue);

      final restore = read('lib/helpers/storage/restore.dart');
      expect(
        restore.contains('initShareConfig(normalizeUnderline: false)'),
        isTrue,
      );
      // 运行时顺序：先 _restoreReadConfig（内部 initShareConfig 跳过归一化），
      // 再在样式偏好写入后归一化。源码里函数定义在后面，不能用定义位置比较。
      final call = restore.indexOf('await _restoreReadConfig(path)');
      final after = restore.indexOf('normalizeUnderlineConfigAfterRestore()');
      expect(call, greaterThan(0));
      expect(after, greaterThan(call));
      final definition = restore.indexOf('static Future<void> _restoreReadConfig(');
      expect(
        restore
            .substring(definition, definition + 2600)
            .contains('initShareConfig(normalizeUnderline: false)'),
        isTrue,
      );
      expect(
        restore
            .substring(after - 200, after)
            .contains('!BackupConfig.ignoreReadConfig'),
        isTrue,
      );
    });
  });
}
