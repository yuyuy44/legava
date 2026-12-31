// 全平台文件识别能力回归
//
// 锁住：扩展名集合统一、分享导入按内容判定、备份 zip 分支、
// 平台声明覆盖、字体目录一致、冷启动超时提示。
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/ui/association/shared_files_activity.dart'
    show localPathFromSharedUri;

void main() {
  String read(String p) => File(p).readAsStringSync();

  test('书籍扩展名单一来源且覆盖上游14种', () {
    final helper = read('lib/utils/book_import_helper.dart');
    for (final ext in [
      'txt',
      'epub',
      'pdf',
      'umd',
      'mobi',
      'azw3',
      'azw',
      'fb2',
      'html',
      'htm',
      'xml',
      'xhtml',
      'mht',
      'mhtml',
    ]) {
      expect(helper.contains("'$ext'"), isTrue, reason: ext);
    }
    final activity = read('lib/ui/association/file_association_activity.dart');
    final vm = read('lib/ui/association/file_association_view_model.dart');
    expect(activity.contains('kSupportedBookExtensions'), isTrue);
    expect(activity.contains('if (_isBookFile(fileName))'), isTrue);
    expect(
      activity.contains('await AssociationImportHelper.importFromUri'),
      isTrue,
    );
    expect(activity.contains('didChangeDependencies'), isFalse);
    expect(
      activity.contains('ref.listen(fileAssociationViewModelProvider'),
      isTrue,
    );
    expect(vm.contains('kSupportedBookExtensions'), isTrue);
    // 两处不再各自维护重复列表
    expect(activity.contains("'.fb2'"), isFalse);
    expect(vm.contains("'.fb2'"), isFalse);
  });

  test('分享导入：zip走备份，其余交fileAssociation按内容判定', () {
    final src = read('lib/ui/association/shared_files_activity.dart');
    expect(src.contains("name.endsWith('.zip')"), isTrue);
    expect(src.contains("_importBackup(bytes"), isTrue);
    expect(src.contains('showImportDataDialog'), isTrue);
    expect(src.contains('type: \'backup\''), isTrue);
    // .txt 不能再按扩展名猜（可能是纯文本书源）
    expect(src.contains("name.endsWith('.txt')"), isFalse);
    expect(src.contains('_importByAssociation(bytes'), isTrue);
    expect(src.contains('await _deleteSharedTempDirectory(dir)'), isTrue);
    expect(src.contains('legava_shared_zip_'), isTrue);
    expect(src.contains('legava_shared_other_'), isTrue);
    // UTF-8 解码而非按码点直转
    expect(src.contains('String.fromCharCodes'), isFalse);
    // 文件名清洗
    expect(src.contains('RegExp('), isTrue);
    expect(src.contains('shared_file'), isTrue);
  });

  test('分享路径含裸百分号仍能生成本地路径', () {
    expect(localPathFromSharedUri('/tmp/100%完成.txt'), '/tmp/100%完成.txt');
    expect(localPathFromSharedUri('/tmp/a%20b.txt'), '/tmp/a b.txt');
    expect(
      localPathFromSharedUri('file:///tmp/a%20b.txt'),
      contains('a b.txt'),
    );
    expect(
      localPathFromSharedUri('file:///tmp/bad%ZZ.txt'),
      contains('bad%ZZ.txt'),
    );
  });

  test('分享导入不再弹目录选择且不再跳无返回的详情页', () {
    final src = read('lib/ui/association/file_association_activity.dart');
    expect(src.contains('_showDirectorySelectionDialog'), isFalse);
    expect(src.contains('defaultBookTreeUri'), isFalse);
    expect(src.contains('importBookFile(filePath)'), isTrue);
    expect(src.contains("context.go('/')"), isTrue);
    expect(src.contains("context.push('/book/"), isFalse);
  });

  test('导入成功背景不再显示错误态', () {
    final src = read('lib/ui/association/file_association_activity.dart');
    expect(src.contains('bool _success = false'), isTrue);
    expect(src.contains('Icons.check_circle_outline'), isTrue);
    expect(src.contains('_success = true'), isTrue);
  });

  test('JSON 导入对话框关闭后结束文件关联页，不残留未知错误页', () {
    final src = read('lib/ui/association/file_association_activity.dart');
    expect(src.contains('void _finishImport()'), isTrue);
    expect(src.contains('context.pop(true)'), isTrue);
    expect(src.contains('.then((_) => _finishImport())'), isTrue);
    final importJson = src.substring(
      src.indexOf('Future<void> _importJsonText('),
      src.indexOf('Future<void> _importBookFile('),
    );
    expect(importJson.contains('_success = true'), isTrue);
    expect(importJson.contains("'unknown_error'"), isFalse);
    expect(src.contains('clearImportData()'), isTrue);
  });

  test('ref.listen 只在 build 内注册，分享导入不会因断言中断', () {
    final src = read('lib/ui/association/file_association_activity.dart');
    final initStart = src.indexOf('void initState()');
    final buildStart = src.indexOf('Widget build(BuildContext context)');
    expect(
      src.substring(initStart, buildStart).contains('ref.listen('),
      isFalse,
    );
    expect(src.substring(buildStart).contains('ref.listen('), isTrue);
  });

  test('冷启动 file scheme 不被当成分享文本', () {
    final recv = read('lib/receivers/shared_receiver_activity.dart');
    expect(recv.contains("if (scheme == 'file') return;"), isTrue);
  });

  test('本地导入页与书架页都接上非书籍拖入处理器', () {
    for (final p in [
      'lib/ui/main/main_activity.dart',
      'lib/ui/book/import/local/import_local_activity.dart',
    ]) {
      expect(
        read(p).contains('handleNonBookDropToSharedFiles'),
        isTrue,
        reason: p,
      );
    }
  });

  test('平台声明覆盖字体/备份/全部书籍格式', () {
    final manifest = read('android/app/src/main/AndroidManifest.xml');
    for (final ext in ['umd', 'fb2', 'ttf', 'otf', 'zip']) {
      expect(
        manifest.contains('\\\\.$ext'),
        isTrue,
        reason: 'Android pathPattern 缺 $ext',
      );
    }
    expect(manifest.contains('font/ttf'), isTrue);
    final plist = read('ios/Runner/Info.plist');
    for (final ext in ['umd', 'fb2', 'ttf', 'otf', 'zip']) {
      expect(plist.contains('<string>$ext</string>'), isTrue, reason: ext);
    }
  });

  test('字体落点与字体设置页一致，冷启动超时有提示', () {
    final shared = read('lib/ui/association/shared_files_activity.dart');
    expect(shared.contains('AppConfig.instance.fontFolder'), isTrue);
    final fontDialog = read('lib/ui/font/font_select_dialog.dart');
    expect(fontDialog.contains('AppPaths.fontDir'), isTrue);
    for (final p in [
      'lib/receivers/android_share_receiver.dart',
      'lib/receivers/ios_file_receiver.dart',
    ]) {
      expect(read(p).contains("AppI18n.t('shared_file_timeout')"), isTrue);
    }
  });

  test('桌面快捷方式副标题已补齐', () {
    final src = read('lib/services/quick_actions_service.dart');
    for (final key in [
      'shortcut_last_read_subtitle',
      'shortcut_read_aloud_subtitle',
      'shortcut_bookshelf_subtitle',
    ]) {
      expect(src.contains(key), isTrue, reason: key);
    }
  });
}
