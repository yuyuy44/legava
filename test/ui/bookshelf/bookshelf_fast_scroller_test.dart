import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('书架快速滚动条开关真正接入两种布局', () {
    final style1 = File(
      'lib/ui/main/bookshelf/style1/books/books_fragment.dart',
    ).readAsStringSync();
    expect(style1.contains('Scrollbar('), isTrue);
    expect(
      style1.contains(
        'thumbVisibility: AppConfig.instance.showBookshelfFastScroller',
      ),
      isTrue,
    );
    expect(style1.contains('controller: _scrollController'), isTrue);

    final style2 = File('lib/ui/main/bookshelf/style2/bookshelf_fragment2.dart')
        .readAsStringSync();
    expect(style2.contains('Scrollbar('), isTrue);
    expect(
      style2.contains('AppConfig.instance.showBookshelfFastScroller'),
      isTrue,
    );
  });

  test('快速滚动条开关变化会触发重建', () {
    final src = File('lib/ui/main/bookshelf/base_bookshelf_fragment.dart')
        .readAsStringSync();
    final start = src.indexOf('AppConfig.instance.showBookshelfFastScroller =');
    final section = src.substring(start, start + 240);
    expect(section.contains('EventBus.recreate'), isTrue);
  });
}
