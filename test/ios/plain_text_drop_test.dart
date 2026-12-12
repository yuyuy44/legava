// 拖入字符串 representation：按类型落盘、清理临时目录、URI 列表不伪装文件。
import 'dart:io';

import 'package:file_drop/desktop_drop.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/ui/widget/book_file_drop_target.dart';

void main() {
  test('拖放接线保持异步落盘与统一共享入口', () {
    final src = File('lib/ui/widget/book_file_drop_target.dart')
        .readAsStringSync();
    expect(src.contains('materializeDroppedStringItems'), isTrue);
    expect(src.contains('item is! DropStringItem'), isTrue);
    expect(src.contains("'text/plain': '.txt'"), isTrue);
    expect(src.contains("'text/html': '.html'"), isTrue);
    expect(src.contains("'text/rtf': '.rtf'"), isTrue);
    expect(src.contains("'text/markdown': '.md'"), isTrue);
    expect(src.contains("mimeType == 'text/uri-list'"), isTrue);
    expect(src.contains('FileDropItem.fileSystem(path: file.path)'), isTrue);
    expect(src.contains('await materialized.dispose()'), isTrue);
    expect(src.contains('await notifier.loadBooks()'), isFalse);

    final shared = File('lib/ui/widget/shared_file_drop_target.dart')
        .readAsStringSync();
    expect(shared.contains('_saveItemsAndOpenSharedFiles'), isTrue);
    expect(shared.contains('isDropUriListItem(item)'), isTrue);
    expect(shared.contains('Directory.systemTemp.createTemp'), isTrue);
    expect(shared.contains("'legava_shared_drop_'"), isTrue);
    expect(
      shared.contains("AppPaths.root${Platform.pathSeparator}import"),
      isFalse,
    );
    expect(shared.contains('sharedFilesOpened'), isTrue);
    expect(shared.contains('route.whenComplete'), isTrue);
    expect(shared.contains('await item.saveTo(target.path)'), isTrue);
    expect(shared.contains('await materialized.dispose()'), isTrue);
  });

  test('纯文本无文件名也落盘为 txt，内容不丢失且临时目录可清理', () async {
    final materialized = await materializeDroppedStringItems([
      const DropStringItem(mimeType: 'text/plain', value: '第一章\n正文内容'),
    ]);
    addTearDown(materialized.dispose);

    expect(materialized.items.length, 1);
    final item = materialized.items.single;
    final file = File(item.path);
    expect(item.name.endsWith('.txt'), isTrue);
    expect(await file.exists(), isTrue);
    expect(await file.readAsString(), '第一章\n正文内容');
  });

  test('纯文本忽略误导性扩展名，HTML/RTF/Markdown 使用对应扩展名', () async {
    final materialized = await materializeDroppedStringItems([
      const DropStringItem(mimeType: 'text/plain', value: 'book'),
      const DropStringItem(mimeType: 'text/html', value: '<p>html</p>'),
      const DropStringItem(mimeType: 'text/rtf', value: '{\\rtf1}'),
      const DropStringItem(mimeType: 'text/markdown', value: '# title'),
    ]);
    addTearDown(materialized.dispose);

    expect(materialized.items.map((item) => pExtension(item.name)).toList(), [
      '.txt',
      '.html',
      '.rtf',
      '.md',
    ]);
  });

  test('URI 列表保持链接形态，不物化为文件', () async {
    const uriItem = DropStringItem(
      mimeType: 'text/uri-list',
      value: 'https://example.com/book.txt',
    );
    final materialized = await materializeDroppedStringItems([uriItem]);
    addTearDown(materialized.dispose);

    expect(materialized.items.single, same(uriItem));
  });

  test('调试日志已清理', () {
    final main = File('lib/main.dart').readAsStringSync();
    expect(main.contains('addRawDropEventListener'), isFalse);
    expect(main.contains('writeDragDebugLog'), isFalse);
    final target = File('lib/ui/widget/book_file_drop_target.dart')
        .readAsStringSync();
    expect(target.contains('writeDragDebugLog'), isFalse);
    expect(File('lib/utils/drag_debug_log.dart').existsSync(), isFalse);
  });
}

String pExtension(String name) {
  final dot = name.lastIndexOf('.');
  return dot < 0 ? '' : name.substring(dot);
}
