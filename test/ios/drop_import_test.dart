// 外部拖入：文件名清洗 + 异常不外泄 + 临时副本退出清理
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('拖入书籍文件名做安全清洗', () {
    final src = File('lib/utils/book_import_helper.dart').readAsStringSync();
    final start = src.indexOf('Future<String?> importDroppedItem');
    final body = src.substring(start, start + 500);
    expect(
      body.contains("replaceAll(RegExp(r'[\\\\/:*?\"<>|\\r\\n]'), '_')"),
      isTrue,
    );
    expect(body.contains("safeName.isEmpty ? 'dropped_book.txt'"), isTrue);
  });

  test('拖入异常不外泄到插件', () {
    final src = File('lib/ui/widget/book_file_drop_target.dart')
        .readAsStringSync();
    expect(src.contains('绝不让异常冒泡到插件 onDrop'), isTrue);
    expect(
      src.contains("AppToast.showMessage(AppI18n.t('book_import_failed'))"),
      isTrue,
    );
    expect(src.contains('if (!mounted) return;'), isTrue);
  });

  test('拖拽落盘与iOS inbox 都标记临时副本', () {
    final drop = File('lib/ui/widget/shared_file_drop_target.dart')
        .readAsStringSync();
    // 两处 push 都带 temp=1
    expect(RegExp(r"'temp': '1'").allMatches(drop).length, 2);
    final ios = File('lib/receivers/ios_file_receiver.dart').readAsStringSync();
    expect(ios.contains("'temp': '1'"), isTrue);
    final android = File('lib/receivers/android_share_receiver.dart')
        .readAsStringSync();
    // Android content:// 不是临时副本，不标记
    expect(android.contains("'temp'"), isFalse);
  });

  test('接收窗口按 temp 标记清理', () {
    final src = File('lib/ui/association/shared_files_activity.dart')
        .readAsStringSync();
    expect(src.contains('if (widget.cleanupOnExit)'), isTrue);
    expect(src.contains('_deleteTempFile(uri)'), isTrue);
  });

  test('导入文件名规则的JS runtime 在异常路径也释放', () {
    final src = File('lib/view_models/local_book.dart').readAsStringSync();
    final start = src.indexOf(
      "final manager = await JsEngineManager.create();",
    );
    final body = src.substring(start, start + 1200);
    expect(body.contains('try {'), isTrue);
    expect(body.contains('} finally {'), isTrue);
    expect(body.contains('await manager.dispose();'), isTrue);
    // 不再有只在成功路径 dispose 的写法
    expect(
      body.indexOf('await manager.dispose();') > body.indexOf('finally'),
      isTrue,
    );
  });
}
