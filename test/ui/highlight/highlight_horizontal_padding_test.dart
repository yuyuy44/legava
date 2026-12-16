import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('高亮左右边距贯通样式、绘制与编辑器', () {
    final style = File('lib/helpers/highlight/highlight_style.dart')
        .readAsStringSync();
    expect(style.contains('final double? horizontalPadding'), isTrue);
    expect(style.contains('resolvedHorizontalPadding'), isTrue);
    expect(style.contains("'horizontalPadding': horizontalPadding"), isTrue);

    final painter = File('lib/helpers/highlight/highlight_fill_painter.dart')
        .readAsStringSync();
    expect(painter.contains('double? horizontalPadding'), isTrue);
    expect(painter.contains('HighlightGeometry.pillClearance('), isTrue);

    final textLine = File('lib/view_models/read/page/entities/text_line.dart')
        .readAsStringSync();
    expect(
      textLine.contains('horizontalPadding: style.resolvedHorizontalPadding'),
      isTrue,
    );

    final editor = File('lib/ui/highlight/edit/highlight_rule_edit_dialog.dart')
        .readAsStringSync();
    expect(editor.contains('_showHorizontalPaddingPicker'), isTrue);
    expect(
      editor.contains("AppI18n.t('highlight_horizontal_padding')"),
      isTrue,
    );
    expect(editor.contains('setMaxValue(64)'), isTrue);
  });

  test('8 语言均有高亮左右边距文案', () {
    for (final locale in [
      'zh',
      'en',
      'zh_TW',
      'zh_HK',
      'ja',
      'pt',
      'es',
      'vi',
    ]) {
      final src = File('assets/i18n/$locale.json').readAsStringSync();
      expect(
        src.contains('"highlight_horizontal_padding"'),
        isTrue,
        reason: locale,
      );
    }
  });
}
