import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/constants/app_schemes.dart';

void main() {
  test('内部 scheme 三兄弟统一识别且大小写不敏感', () {
    for (final scheme in ['legado', 'yuedu', 'legava', 'LEGADO']) {
      expect(isInternalScheme(scheme), isTrue, reason: scheme);
    }
    for (final scheme in ['http', 'https', 'file', '', null]) {
      expect(isInternalScheme(scheme), isFalse, reason: '$scheme');
    }
  });

  test('业务代码不再逐处硬编码三协议判断', () {
    final files = [
      'lib/receivers/shared_receiver_activity.dart',
      'lib/ui/book/read/chapter_web_view_page.dart',
      'lib/ui/browser/browser_page.dart',
      'lib/ui/browser/web_view_activity.dart',
      'lib/ui/dict/dict_dialog.dart',
      'lib/ui/login/source_login_dialog.dart',
      'lib/ui/widget/dialog/bottom_web_view_sheet.dart',
      'lib/ui/widget/dialog/text_dialog.dart',
    ];
    for (final path in files) {
      final src = File(path).readAsStringSync();
      expect(
        src.contains("scheme == 'legado' || scheme == 'yuedu'"),
        isFalse,
        reason: path,
      );
      expect(src.contains('isInternalScheme('), isTrue, reason: path);
    }
  });
}
