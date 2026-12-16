import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('目录长列表接入平台感知滚动条', () {
    final src = File('lib/ui/book/toc/chapter_list_fragment.dart')
        .readAsStringSync();
    final start = src.indexOf('Widget build(BuildContext context)');
    final section = src.substring(start);
    expect(section.contains('Scrollbar('), isTrue);
    expect(section.contains('controller: _scrollController'), isTrue);
    expect(section.contains('TargetPlatform.windows'), isTrue);
    expect(section.contains('SuperListView.builder('), isTrue);
    expect(section.contains('_listController.jumpToItem'), isFalse);
  });
}
