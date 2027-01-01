import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('iOS 安全作用域文件夹书签原生与 Dart 通道一致', () {
    final swift = File('ios/Runner/AppDelegate.swift').readAsStringSync();
    expect(swift.contains('name: "legava/ios_folder_link"'), isTrue);
    expect(swift.contains('UIDocumentPickerViewController('), isTrue);
    expect(swift.contains('forOpeningContentTypes: [UTType.folder]'), isTrue);
    expect(swift.contains('.withSecurityScope'), isFalse);
    expect(swift.contains('startAccessingSecurityScopedResource()'), isTrue);
    expect(swift.contains('options: []'), isTrue);
    expect(swift.contains('resolvingBookmarkData:'), isTrue);
    expect(swift.contains('case "pickFolder"'), isTrue);
    expect(swift.contains('case "resolveFolder"'), isTrue);
    expect(swift.contains('case "clearFolder"'), isTrue);

    final dart = File('lib/helpers/file/linked_folder.dart').readAsStringSync();
    expect(dart.contains("MethodChannel('legava/ios_folder_link')"), isTrue);
    expect(dart.contains("invokeMethod<Map>('resolveFolder')"), isTrue);
    expect(dart.contains("invokeMethod<Map>('pickFolder')"), isTrue);
    expect(dart.contains("invokeMethod<bool>('clearFolder')"), isTrue);
  });

  test('文件管理根目录优先使用关联文件夹', () {
    final root = File('lib/helpers/file/storage_root.dart').readAsStringSync();
    expect(root.contains('await LinkedFolder.resolve()'), isTrue);
    final vm = File('lib/ui/file/file_manage_view_model.dart')
        .readAsStringSync();
    expect(vm.contains('Future<void> refreshRoot()'), isTrue);
    final ui = File('lib/ui/file/file_manage_activity.dart').readAsStringSync();
    expect(ui.contains("'link_system_folder'"), isTrue);
    expect(ui.contains("'unlink_system_folder'"), isTrue);
    expect(ui.contains('_linkedFolderName ?? AppI18n.t(\'root_dir\')'), isTrue);
    final zh = File('assets/i18n/zh.json').readAsStringSync();
    expect(zh.contains('"link_system_folder"'), isTrue);
  });
}
