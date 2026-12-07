// 纯文本拖入（Shu 等只注册 public.plain-text 的源）：透传文件名 + 本端落盘
import 'dart:io';

import 'package:file_drop/desktop_drop.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/ui/widget/book_file_drop_target.dart';

void main() {
  test('fork 的 .string 分支透传 suggestedName', () {
    final src = File(
      'third_party/file_drop/ios/file_drop/Sources/file_drop/FileDropPlugin.swift',
    ).readAsStringSync();
    final start = src.indexOf('case .string(let typeIdentifier):');
    final end = src.indexOf('group.notify(queue: .main)');
    final body = src.substring(start, end);
    expect(body.contains('provider.suggestedName'), isTrue);
    expect(body.contains('"dropped_book.txt"'), isTrue);
  });

  test('DropStringItem 支持 name 且 channel 透传', () {
    final item = File(
      'third_party/file_drop/lib/src/file_item.dart',
    ).readAsStringSync();
    expect(item.contains('String name = \'\','), isTrue);
    expect(item.contains('super(\'\', name: name'), isTrue);
    final channel = File(
      'third_party/file_drop/lib/src/channel.dart',
    ).readAsStringSync();
    expect(
      RegExp(r"name: \(entry\['name'\] as String\?\)").allMatches(channel).length,
      2,
    );
  });

  test('本端把纯文本项落盘为 .txt 再导入', () {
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

  test('data-only UTI 回退：文件表示失败时按 data 落盘', () {
    final src = File(
      'third_party/file_drop/ios/file_drop/Sources/file_drop/FileDropPlugin.swift',
    ).readAsStringSync();
    expect(
      src.contains('provider.loadDataRepresentation(forTypeIdentifier: typeIdentifier)'),
      isTrue,
    );
    expect(src.contains('stageDataToDirectory('), isTrue);
    expect(src.contains('"item_\\(index)"'), isTrue);
  });

  test('拖放诊断与坐标命中兜底', () {
    final main = File('lib/main.dart').readAsStringSync();
    expect(main.contains('addRawDropEventListener'), isTrue);
    expect(main.contains('writeDragDebugLog'), isTrue);
    final debug = File('lib/utils/drag_debug_log.dart').readAsStringSync();
    expect(debug.contains('drag_debug_log.txt'), isTrue);
    final appLog = File('lib/constants/app_log.dart').readAsStringSync();
    expect(appLog.contains('drop-diagnostic'), isFalse);
    expect(appLog.contains('putDropDiagnostic'), isFalse);
    final channel = File(
      'third_party/file_drop/lib/src/channel.dart',
    ).readAsStringSync();
    expect(channel.contains('_fallbackTargetHits(globalPosition, previews)'), isTrue);
    final target = File(
      'lib/ui/widget/book_file_drop_target.dart',
    ).readAsStringSync();
    expect(target.contains('书架收到 onDrop'), isTrue);
  });

  test('纯文本无文件名也落盘为 txt，内容不丢失', () async {
    final items = await materializeDroppedStringItems([
      const DropStringItem(
        mimeType: 'text/plain',
        value: '第一章\n正文内容',
        name: '',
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
