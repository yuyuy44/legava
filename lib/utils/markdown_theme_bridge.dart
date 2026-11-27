library;

import 'package:flutter/painting.dart';
import 'package:flutter/rendering.dart' show FlexColumnWidth, TableBorder;
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:material_ui/material_ui.dart' show ThemeData;

/// fromTheme 只收旧版 ThemeData；直接构造也顺带让暗色主题取到真实配色。
///
/// 每个文字字段都显式带主题色：flutter_markdown_plus 内部走 Flutter 版
/// Theme.of，在本项目 material_ui 主题下会回落成亮色 fallback（黑字），
/// 缺色字段在深色背景上就会看不清。
MarkdownStyleSheet markdownStyleSheet(ThemeData theme) {
  final body = theme.textTheme.bodyMedium ?? const TextStyle(fontSize: 14);
  final fontSize = body.fontSize ?? 14.0;
  return MarkdownStyleSheet(
    a: TextStyle(color: theme.colorScheme.primary),
    p: body,
    pPadding: EdgeInsets.zero,
    code: body.copyWith(
      backgroundColor: theme.cardTheme.color,
      fontFamily: 'monospace',
      fontSize: fontSize * 0.85,
    ),
    h1: theme.textTheme.headlineSmall?.copyWith(color: body.color),
    h1Padding: EdgeInsets.zero,
    h2: theme.textTheme.titleLarge?.copyWith(color: body.color),
    h2Padding: EdgeInsets.zero,
    h3: theme.textTheme.titleMedium?.copyWith(color: body.color),
    h3Padding: EdgeInsets.zero,
    h4: theme.textTheme.bodyLarge?.copyWith(color: body.color),
    h4Padding: EdgeInsets.zero,
    h5: theme.textTheme.bodyLarge?.copyWith(color: body.color),
    h5Padding: EdgeInsets.zero,
    h6: theme.textTheme.bodyLarge?.copyWith(color: body.color),
    h6Padding: EdgeInsets.zero,
    em: body.copyWith(fontStyle: FontStyle.italic),
    strong: body.copyWith(fontWeight: FontWeight.bold),
    del: body.copyWith(decoration: TextDecoration.lineThrough),
    blockquote: body,
    img: body,
    checkbox: body.copyWith(color: theme.primaryColor),
    blockSpacing: 8.0,
    listIndent: 24.0,
    listBullet: body,
    listBulletPadding: const EdgeInsets.only(right: 4),
    tableHead: body.copyWith(fontWeight: FontWeight.w600),
    tableBody: body,
    tableHeadAlign: TextAlign.center,
    tablePadding: const EdgeInsets.only(bottom: 4.0),
    tableBorder: TableBorder.all(color: theme.dividerColor),
    tableColumnWidth: const FlexColumnWidth(),
    tableCellsPadding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
    tableCellsDecoration: const BoxDecoration(),
    blockquotePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
    blockquoteDecoration: BoxDecoration(
      color: theme.colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(3),
      border: Border(
        left: BorderSide(color: theme.colorScheme.primary, width: 3),
      ),
    ),
    codeblockPadding: const EdgeInsets.all(8.0),
    codeblockDecoration: BoxDecoration(
      color: theme.cardTheme.color ?? theme.cardColor,
      borderRadius: BorderRadius.circular(2.0),
    ),
    horizontalRuleDecoration: BoxDecoration(
      border: Border(top: BorderSide(width: 5.0, color: theme.dividerColor)),
    ),
  );
}

/// 在主题样式基础上把正文改为等宽字体，保留主题文字色。
///
/// 不能用 `copyWith(p: TextStyle(fontFamily: 'monospace'))`——那会用一个
/// 无色的新 TextStyle 整体替换掉带主题色的 p，深色下回落成黑字。
MarkdownStyleSheet monospaceMarkdownStyleSheet(ThemeData theme) {
  final base = markdownStyleSheet(theme);
  final body = base.p ?? const TextStyle();
  return base.copyWith(p: body.copyWith(fontFamily: 'monospace'));
}
