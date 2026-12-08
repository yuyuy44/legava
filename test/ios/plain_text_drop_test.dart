// 纯文本拖入：本端落盘为 txt 后导入
import 'dart:io';

import 'package:file_drop/desktop_drop.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/ui/widget/book_file_drop_target.dart';

void main() {
  test('本端把纯文本项落盘为 txt 再导入', () {
    final src = File(
      'lib/ui/widget/book_file_drop_target.dart',
    ).readAsStringSync();
    expect(src.contains('materializeDroppedStringItems'), isTrue);
    expect(src.contains('item is! DropStringItem'), isTrue);
    expect(src.contains('endsWith(\'.txt\')'), isTrue);
    expect(src.contains('fallbackName = \'dropped_book.txt\''), isTrue);
    expect(src.contains('FileDropItem.fileSystem(path: file.path)'), isTrue);
    final shared = File(
      'lib/ui/widget/shared_file_drop_target.dart',
    ).readAsStringSync();
    expect(shared.contains('materializeDroppedStringItems('), isTrue);
  });

  test('调试日志已清理', () {
    final main = File('lib/main.dart').readAsStringSync();
    expect(main.contains('addRawDropEventListener'), isFalse);
    expect(main.contains('writeDragDebugLog'), isFalse);
    final target = File(
      'lib/ui/widget/book_file_drop_target.dart',
    ).readAsStringSync();
    expect(target.contains('writeDragDebugLog'), isFalse);
    expect(File('lib/utils/drag_debug_log.dart').existsSync(), isFalse);
  });

  test('纯文本无文件名也落盘为 txt，内容不丢失', () async {
    final items = await materializeDroppedStringItems([
      const DropStringItem(
        mimeType: 'text/plain',
        value: '第一章\n正文内容',
      ),
    ]);
    expect(items.length, 1);
    final file = File(items.single.path);
    addTearDown(() async {
      if (await file.parent.exists()) {
        await file.parent.delete(recursive: true);
      }
    });
    expect(items.single.name.endsWith('.txt'), isTrue);
    expect(await file.exists(), isTrue);
    expect(await file.readAsString(), '第一章\n正文内容');
  });
}
