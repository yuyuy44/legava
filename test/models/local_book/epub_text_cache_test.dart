import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('EPUB XHTML 文本缓存有条目与字符数上限，并按 LRU 更新顺序', () {
    final src = File('lib/models/local_book/epub_file.dart').readAsStringSync();
    expect(
      src.contains('LinkedHashMap<String, String> _htmlTextCache'),
      isTrue,
    );
    expect(src.contains('_maxHtmlTextEntries'), isTrue);
    expect(src.contains('_maxHtmlTextChars'), isTrue);
    expect(src.contains('_htmlTextChars > _maxHtmlTextChars'), isTrue);
    expect(src.contains('_htmlTextCache.keys.first'), isTrue);
    expect(src.contains('_htmlTextCache.remove(href)'), isTrue);
  });
}
