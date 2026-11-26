import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// P1-C 护栏：UpdateDialog 多下载源/忽略版本、ImportDataDialog、
/// SAF 二进制读取（批量书籍导入需底层多文件分享插件，未做假入口）。
void main() {
  test('UpdateInfo 含多下载源与元数据字段', () {
    final src = File('lib/helpers/update/app_update.dart').readAsStringSync();
    for (final f in [
      'backupDownloadUrl',
      'mirrorDownloadUrl',
      'alternateMirrorDownloadUrl',
      'size',
      'createdAt',
      'isBeta',
    ]) {
      expect(src.contains('final '), isTrue);
      expect(src.contains(f), isTrue, reason: 'UpdateInfo 缺 $f');
    }
    expect(src.contains('withDownloadUrl('), isTrue);
  });

  test('更新地址解析对齐上游 Selector', () {
    final src = File('lib/helpers/update/app_update_selector.dart')
        .readAsStringSync();
    for (final fn in [
      'resolveAppUpdateDownloadUrl',
      'resolveAppUpdateMirrorUrl',
      'resolveAppUpdateAlternateMirrorUrl',
      'resolveAppUpdateBackupUrl',
      'isIgnoredAppUpdate',
    ]) {
      expect(src.contains(fn), isTrue, reason: '缺 $fn');
    }
    expect(src.contains('cdn.mgz.la/app/'), isTrue);
    expect(src.contains('cdn.gigu.edu.kg/app/'), isTrue);
    expect(src.contains('cdn.mgz.edu.kg/app/'), isTrue);
  });

  test('UpdateDialog 有多源菜单与忽略版本', () {
    final src = File('lib/ui/about/update_dialog.dart').readAsStringSync();
    expect(src.contains("'__ignore'"), isTrue);
    expect(src.contains("'__open_browser'"), isTrue);
    expect(src.contains('LocalConfig.ignoreUpdateVersion'), isTrue);
    expect(src.contains('withDownloadUrl(value)'), isTrue);
    expect(src.contains('_buildMetadata('), isTrue);
  });

  test('ImportDataDialog 接上书架与备份导入', () {
    final dialog = File('lib/ui/association/import_data_dialog.dart')
        .readAsStringSync();
    expect(dialog.contains("widget.type == 'bookshelf'"), isTrue);
    expect(dialog.contains("widget.type == 'backup'"), isTrue);
    expect(dialog.contains('importBookshelfByJson('), isTrue);
    expect(dialog.contains('Restore.restore('), isTrue);

    final vm = File('lib/ui/association/file_association_view_model.dart')
        .readAsStringSync();
    expect(vm.contains("onImportSuccess('backup', uri)"), isTrue);

    final ui = File('lib/ui/association/file_association_activity.dart')
        .readAsStringSync();
    expect(ui.contains("case 'bookshelf':"), isTrue);
    expect(ui.contains("case 'backup':"), isTrue);
  });

  test('Android SAF 支持二进制读取（备份 zip 落盘）', () {
    final dart = File('lib/ui/association/association_import_helper.dart')
        .readAsStringSync();
    expect(dart.contains("invokeMethod<Uint8List>('readBytes'"), isTrue);
    final kt = File(
      'android/app/src/main/kotlin/xy/legava/reader/MainActivity.kt',
    ).readAsStringSync();
    expect(kt.contains('call.method == "readBytes"'), isTrue);
  });
}
