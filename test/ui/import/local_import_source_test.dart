// 本地导入来源选择 + 全局字体缩放 + 选目录入口回归
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  String read(String p) => File(p).readAsStringSync();

  test('导入页单入口弹出来源选择窗口', () {
    final src = read('lib/ui/book/import/local/import_local_activity.dart');
    expect(src.contains('_showImportSourceDialog'), isTrue);
    // 只两项：系统文件管理器 / 内部文件管理器
    for (final key in ['sys_file_picker', 'app_file_picker']) {
      expect(src.contains("'$key'"), isTrue, reason: key);
    }
    // 单入口：AppBar folder 图标与空态按钮共用同一个弹窗
    expect(src.contains('_showFolderSourceDialog'), isFalse);
    // 空态不再有独立的「选择文件夹」「选择多个文件」两个按钮
    expect(src.contains("label: Text('select_multiple_files'"), isFalse);
  });

  test('压缩包点击可列举并选择包内书籍', () {
    final src = read('lib/ui/book/import/local/import_local_activity.dart');
    expect(src.contains('_archiveExtensions'), isTrue);
    expect(src.contains('_isSupportedArchive(item.name)'), isTrue);
    expect(src.contains('ArchiveUtils.deCompress('), isTrue);
    expect(src.contains('importArchiveFile('), isTrue);
    expect(src.contains('SimpleDialog('), isTrue);
    expect(src.contains('当前导入界面不支持压缩包格式'), isFalse);
  });

  test('中文文案使用「内部文件管理器」', () {
    final expected = {'zh': '内部文件管理器', 'zh_HK': '內部文件管理器', 'zh_TW': '內部資料夾管理器'};
    for (final entry in expected.entries) {
      final json = read('assets/i18n/${entry.key}.json');
      expect(
        json.contains('"app_file_picker": "${entry.value}"'),
        isTrue,
        reason: entry.key,
      );
      expect(json.contains('自带文件选择器'), isFalse, reason: entry.key);
      expect(json.contains('自帶文件選擇器'), isFalse, reason: entry.key);
      expect(json.contains('內建資料夾選擇器'), isFalse, reason: entry.key);
    }
  });

  test('内部文件管理器复用 FilePickerDialog 回调', () {
    final src = read('lib/ui/book/import/local/import_local_activity.dart');
    expect(src.contains('mode: HandleFileContract.file'), isTrue);
    expect(src.contains('implements FilePickerCallback'), isTrue);
  });

  test('选目录统一弹两项，iOS 禁用系统项', () {
    final src = read('lib/ui/file/internal_directory_picker.dart');
    expect(src.contains("'sys_file_picker'"), isTrue);
    expect(src.contains("'app_file_picker'"), isTrue);
    expect(src.contains('enabled: !ios'), isTrue);
    expect(src.contains('getDirectoryPath()'), isTrue);
    expect(src.contains('pickInternalDirectory('), isTrue);
  });

  test('全局字体缩放到 MediaQuery，范围 0.8~1.6', () {
    final src = read('lib/legava_app.dart');
    expect(src.contains('AppConfig.instance.fontScale / 10.0'), isTrue);
    expect(src.contains('configured >= 0.8 && configured <= 1.6'), isTrue);
    expect(src.contains('TextScaler.linear(scale)'), isTrue);
  });
}
