import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('JS DOM 与位图注册表有上限并按 LRU 刷新', () {
    final src = File('lib/helpers/js_packages.dart').readAsStringSync();
    expect(src.contains("import 'dart:collection';"), isTrue);
    expect(src.contains('LinkedHashMap<int, html.Element> _elements'), isTrue);
    expect(src.contains('_maxRegisteredElements'), isTrue);
    expect(src.contains('LinkedHashMap<int, img.Image> _bitmaps'), isTrue);
    expect(src.contains('_maxRegisteredBitmaps'), isTrue);
    expect(
      src.contains('while (_elements.length > _maxRegisteredElements)'),
      isTrue,
    );
    expect(
      src.contains('while (_bitmaps.length > _maxRegisteredBitmaps)'),
      isTrue,
    );
    expect(src.contains('_elements.remove(key);'), isTrue);
    expect(src.contains('_bitmaps.remove(key);'), isTrue);
  });
}
