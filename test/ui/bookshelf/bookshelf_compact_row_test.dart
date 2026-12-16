import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('紧凑书架作者行使用弹性布局并窄屏隐藏时间', () {
    final src = File(
      'lib/ui/main/bookshelf/style1/books/books_adapter_list.dart',
    ).readAsStringSync();
    final start = src.indexOf('// 作者 + 最后更新时间');
    final end = src.indexOf('// 阅读进度（紧凑模式已并入作者行', start);
    final section = src.substring(start, end);
    expect(section.contains('LayoutBuilder('), isTrue);
    expect(section.contains('constraints.maxWidth >= 220'), isTrue);
    expect(section.contains('Expanded('), isTrue);
    expect(section.contains('Flexible('), isTrue);
  });
}
