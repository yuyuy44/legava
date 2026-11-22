import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// EInk 的黑白是生效主题的派生值。所有按「当前背景/主色」推导文字色的
/// widget 必须走 AppConfig.cur* / ThemeConfig.getAccentColor()，
/// 不能自己写 isNightTheme ? 夜间值 : 日间值 —— 那会绕过 EInk 派生。
void main() {
  const widgetFiles = <String>[
    'lib/ui/widget/text/primary_text_view.dart',
    'lib/ui/widget/text/secondary_text_view.dart',
    'lib/ui/widget/select_action_bar.dart',
    'lib/ui/widget/detail_seek_bar.dart',
    'lib/ui/widget/text/accent_stroke_text_view.dart',
    'lib/ui/widget/text/stroke_text_view.dart',
    'lib/ui/book/read/read_menu.dart',
    'lib/ui/book/manga/read_manga_activity.dart',
    'lib/ui/book/read/config/auto_read_dialog.dart',
    'lib/ui/book/read/config/bg_text_config_dialog.dart',
    'lib/ui/book/read/config/more_config_dialog.dart',
    'lib/ui/book/read/config/padding_config_dialog.dart',
    'lib/ui/book/read/config/read_aloud_dialog.dart',
    'lib/ui/book/read/config/read_style_dialog.dart',
    'lib/ui/book/read/config/tip_config_dialog.dart',
    'lib/ui/book/manga/config/manga_color_filter_dialog.dart',
    'lib/ui/book/manga/config/manga_epaper_dialog.dart',
    'lib/ui/book/manga/config/manga_footer_setting_dialog.dart',
  ];

  final currentColorPattern = RegExp(
    r'Color\(AppConfig\.instance\.color'
    r'(BottomBackground|Background|Primary|Accent)(Night)?\)',
  );

  test('取当前色的 widget 不直接读日/夜配色字段', () {
    for (final path in widgetFiles) {
      final src = File(path).readAsStringSync();
      expect(
        currentColorPattern.hasMatch(src),
        isFalse,
        reason: '$path 应走 cur* / getAccentColor() 派生当前色',
      );
    }
  });

  test('强调色统一走 ThemeConfig.getAccentColor（含 EInk 派生）', () {
    for (final path in [
      'lib/ui/book/read/config/read_style_dialog.dart',
      'lib/ui/book/read/config/bg_text_config_dialog.dart',
    ]) {
      final src = File(path).readAsStringSync();
      expect(
        src.contains('getAccentColor()'),
        isTrue,
        reason: '$path 强调色未走统一入口',
      );
    }
  });
}
