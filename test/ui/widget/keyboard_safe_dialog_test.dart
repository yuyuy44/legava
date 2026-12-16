import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('输入型弹窗统一接入键盘安全包装', () {
    const paths = [
      'lib/ui/widget/dialog/import_url_dialog.dart',
      'lib/ui/widget/dialog/text_dialog.dart',
      'lib/ui/login/source_login_dialog.dart',
    ];
    for (final path in paths) {
      final src = File(path).readAsStringSync();
      expect(src.contains('keyboard_safe_dialog.dart'), isTrue, reason: path);
      expect(
        src.contains('KeyboardSafeDialog') ||
            src.contains('KeyboardSafeContent'),
        isTrue,
        reason: path,
      );
    }
  });

  test('键盘安全包装使用 viewInsets 并未重复消耗', () {
    final src = File('lib/ui/widget/dialog/keyboard_safe_dialog.dart')
        .readAsStringSync();
    expect(src.contains('MediaQuery.viewInsetsOf(context).bottom'), isTrue);
    expect(src.contains('MediaQuery.removeViewInsets'), isTrue);
    expect(src.contains('removeBottom: true'), isTrue);
    expect(src.contains('AnimatedPadding'), isTrue);
  });
}
