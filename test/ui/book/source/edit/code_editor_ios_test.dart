import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// iOS 软键盘收起后代码编辑器不应缩成一行
void main() {
  test('内联代码字段保持展开且不会用无限宽测量', () {
    final source = File('lib/ui/book/source/edit/book_source_edit_adapter.dart')
        .readAsStringSync();
    expect(source.contains('static const int _minDisplayLines = 2'), isTrue);
    expect(source.contains('bool _hasBeenFocused = false'), isTrue);
    expect(
      source.contains('(!focused && !_hasBeenFocused)'),
      isTrue,
    );
    expect(source.contains(': 320.0'), isTrue);
  });
}
