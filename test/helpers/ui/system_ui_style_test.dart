import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/ui/system_ui_style.dart';

void main() {
  test('深色图标同时设置 iOS 与 Android 字段', () {
    final dark = systemUiStyle(darkIcons: true);
    expect(dark.statusBarBrightness, Brightness.light);
    expect(dark.statusBarIconBrightness, Brightness.dark);

    final light = systemUiStyle(darkIcons: false);
    expect(light.statusBarBrightness, Brightness.dark);
    expect(light.statusBarIconBrightness, Brightness.light);
  });

  test('业务代码不再直接构造 SystemUiOverlayStyle', () {
    for (final path in [
      'lib/helpers/config/theme_config.dart',
      'lib/ui/book/read/base_read_book_activity.dart',
      'lib/ui/book/read/read_book_activity.dart',
      'lib/ui/book/read/config/read_style_preview.dart',
      'lib/ui/widget/title_bar.dart',
    ]) {
      final src = File(path).readAsStringSync();
      expect(src.contains('SystemUiOverlayStyle('), isFalse, reason: path);
      expect(src.contains('systemUiStyle('), isTrue, reason: path);
    }
  });
}
