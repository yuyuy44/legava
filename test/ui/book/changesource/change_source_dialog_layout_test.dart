import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('换源窗口铺满宽度并给输入框留足空间', () {
    final src = File('lib/ui/book/changesource/change_book_source_dialog.dart')
        .readAsStringSync();
    expect(src.contains('insetPadding: EdgeInsets.zero'), isTrue);
    expect(src.contains('width: MediaQuery.of(context).size.width,'), isTrue);
    expect(src.contains('size.width * 0.9'), isFalse);
    expect(src.contains('prefixIcon: const Icon(Icons.search)'), isFalse);
    expect(src.contains('ElevatedButton.icon('), isFalse);
    expect(src.contains("tooltip: 'search'.getString(context)"), isTrue);
    expect(
      src.contains('onPressed: state.isLoading ? null : _startSearch'),
      isTrue,
    );
    expect(src.contains('isDense: true'), isTrue);
  });

  test('换源菜单无末尾无意义分割线（对齐上游 change_source.xml）', () {
    final src = File('lib/ui/book/changesource/change_book_source_dialog.dart')
        .readAsStringSync();
    expect(src.contains('PopupMenuDivider'), isFalse);
    final menuStart = src.indexOf('PopupMenuButton<String>(');
    final menuEnd = src.indexOf('icon: const Icon(Icons.close)', menuStart);
    expect(menuEnd, greaterThan(menuStart));
    expect(src.substring(menuStart, menuEnd).contains('refresh_list'), isTrue);
  });
}
