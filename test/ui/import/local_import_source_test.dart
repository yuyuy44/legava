// 本地导入来源选择 + 全局字体缩放回归
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  String read(String p) => File(p).readAsStringSync();

  test('导入页单入口弹出来源选择窗口', () {
    final src = read(
      'lib/ui/book/import/local/import_local_activity.dart',
    );
    expect(src.contains('_showImportSourceDialog'), isTrue);
    // 四个来源：系统/内部文件、系统/内部文件夹
    for (final key in [
      'sys_file_picker',
      'app_file_picker',
      'sys_folder_picker',
      'app_folder_picker',
    ]) {
      expect(src.contains("'$key'"), isTrue, reason: key);
    }
    // 空态不再有独立的「选择文件夹」「选择多个文件」两个按钮
    expect(src.contains("label: Text('select_multiple_files'"), isFalse);
  });

  test('内部文件管理器复用 FilePickerDialog 回调', () {
    final src = read(
      'lib/ui/book/import/local/import_local_activity.dart',
    );
    expect(src.contains('mode: HandleFileContract.dir'), isTrue);
    expect(src.contains('mode: HandleFileContract.file'), isTrue);
    expect(src.contains('implements FilePickerCallback'), isTrue);
  });

  test('全局字体缩放到 MediaQuery，范围 0.8~1.6', () {
    final src = read('lib/legava_app.dart');
    expect(src.contains('AppConfig.instance.fontScale / 10.0'), isTrue);
    expect(src.contains('configured >= 0.8 && configured <= 1.6'), isTrue);
    expect(src.contains('TextScaler.linear(scale)'), isTrue);
  });
}
