// 纯文本拖入（Shu 等只注册 public.plain-text 的源）：透传文件名 + 本端落盘
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('fork 的 .string 分支透传 suggestedName', () {
    final src = File(
      'third_party/file_drop/ios/file_drop/Sources/file_drop/FileDropPlugin.swift',
    ).readAsStringSync();
    final start = src.indexOf('case .string(let typeIdentifier):');
    final end = src.indexOf('group.notify(queue: .main)');
    final body = src.substring(start, end);
    expect(body.contains('entry["name"] = name'), isTrue);
    expect(body.contains('provider.suggestedName'), isTrue);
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
    expect(src.contains('_materializeStringItems'), isTrue);
    expect(src.contains('item is! DropStringItem'), isTrue);
    expect(src.contains('endsWith(\'.txt\')'), isTrue);
    expect(src.contains('FileDropItem.fileSystem(path: file.path)'), isTrue);
  });
}
