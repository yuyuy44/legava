/// material_ui.ThemeData → flutter/material ThemeData 的桥接
///
/// Flutter 3.50 把 `package:flutter/material.dart` 标记为 deprecated，
/// `dart fix` 会把项目里的 import 迁到 `package:material_ui/material_ui.dart`。
/// 该包是 Material 库的一份拷贝，`ThemeData` / `TextTheme` / `CardThemeData`
/// 都是**独立类型**；而 `flutter_markdown_plus` 的
/// `MarkdownStyleSheet.fromTheme` 仍要求 `package:flutter/material.dart`
/// 的 `ThemeData`，直接传会编译报 `argument_type_not_assignable`。
///
/// 这里只映射 `fromTheme` 实际读取的字段（见 flutter_markdown_plus
/// `src/style_sheet.dart`），`TextStyle` / `Color` 等基础类型两边共用，
/// 因此无需逐字段转换文字样式。
///
/// **勿运行 dart fix**：它会换成 material_ui，而下游 flutter_markdown_plus
/// 要求旧的 flutter/material ThemeData，换掉会导致类型不匹配。
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter_material;
import 'package:material_ui/material_ui.dart' as material_ui;

/// 把 [`material_ui.ThemeData`] 转成 flutter/material 的 `ThemeData`。
flutter_material.ThemeData markdownThemeData(material_ui.ThemeData theme) {
  final text = theme.textTheme;
  return flutter_material.ThemeData(
    primaryColor: theme.primaryColor,
    cardTheme: flutter_material.CardThemeData(color: theme.cardTheme.color),
    textTheme: flutter_material.TextTheme(
      bodySmall: text.bodySmall,
      bodyMedium: text.bodyMedium,
      bodyLarge: text.bodyLarge,
      headlineSmall: text.headlineSmall,
      titleMedium: text.titleMedium,
      titleLarge: text.titleLarge,
    ),
  );
}
