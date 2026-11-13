import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/utils/markdown_theme_bridge.dart';
import 'package:material_ui/material_ui.dart' as material_ui;

void main() {
  test('样式表按真实主题构造，字号与等宽代码保持 fromTheme 语义', () {
    final theme = material_ui.ThemeData.light();
    final sheet = markdownStyleSheet(theme);
    final body = theme.textTheme.bodyMedium!;

    expect(sheet.p, body);
    expect(sheet.code?.fontFamily, 'monospace');
    expect(sheet.code?.fontSize, (body.fontSize ?? 14.0) * 0.85);
    expect(sheet.code?.backgroundColor, theme.cardTheme.color);
    expect(sheet.h1, theme.textTheme.headlineSmall);
    expect(sheet.checkbox?.color, theme.primaryColor);
    expect(sheet.tableBorder, isNotNull);
    expect(sheet.listIndent, 24.0);
  });

  test('暗色主题下代码块与引用块跟随主题，不再落回亮色默认值', () {
    final light = material_ui.ThemeData.light();
    final dark = material_ui.ThemeData.dark();
    final lightSheet = markdownStyleSheet(light);
    final darkSheet = markdownStyleSheet(dark);

    BoxDecoration decorationOf(Decoration? d) => d as BoxDecoration;
    expect(decorationOf(lightSheet.codeblockDecoration).color,
        light.cardTheme.color ?? light.cardColor);
    expect(decorationOf(darkSheet.codeblockDecoration).color,
        dark.cardTheme.color ?? dark.cardColor);
    expect(decorationOf(lightSheet.blockquoteDecoration).color,
        light.colorScheme.surfaceContainerHighest);
    expect(decorationOf(darkSheet.blockquoteDecoration).color,
        dark.colorScheme.surfaceContainerHighest);
    expect(decorationOf(lightSheet.blockquoteDecoration).color,
        isNot(decorationOf(darkSheet.blockquoteDecoration).color));
  });
}
