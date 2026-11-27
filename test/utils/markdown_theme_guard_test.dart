import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 深色主题文字护栏：所有 Markdown 渲染必须走主题桥接，保留文字色
void main() {
  final markdownFiles = <String>[
    'lib/ui/widget/dialog/text_dialog.dart',
    'lib/ui/main/main_activity_parts.dart',
    'lib/ui/about/about_activity.dart',
    'lib/ui/about/update_dialog.dart',
    'lib/ui/association/file_association_activity.dart',
    'lib/ui/book/import/base_import_book_activity.dart',
    'lib/ui/book/info/book_info_activity.dart',
    'lib/ui/book/read/book_memo_dialog.dart',
    'lib/ui/help/help_page.dart',
  ];

  for (final path in markdownFiles) {
    test('$path 用主题桥接且不抹掉文字色', () {
      final src = File(path).readAsStringSync();
      if (!src.contains('MarkdownBody(')) return;

      expect(
        src.contains('markdownStyleSheet(') ||
            src.contains('monospaceMarkdownStyleSheet('),
        isTrue,
        reason: '$path 的 MarkdownBody 未使用主题桥接',
      );
      // 无色的 copyWith(p: TextStyle(...)) 会整体替换带主题色的 p，
      // 深色下回落亮色 fallback 变成黑字。
      expect(
        src.contains('copyWith(p: const TextStyle('),
        isFalse,
        reason: '$path 用无色 TextStyle 覆盖了 p，深色下会变黑字',
      );
      // 裸构造 MarkdownStyleSheet(p: ...) 同样无色（桥接文件自身除外）
      expect(
        RegExp(r'styleSheet:\s*MarkdownStyleSheet\(').hasMatch(src),
        isFalse,
        reason: '$path 裸构造 MarkdownStyleSheet，深色下会变黑字',
      );
    });
  }

  test('桥接函数给所有文字字段带主题色', () {
    final src = File('lib/utils/markdown_theme_bridge.dart')
        .readAsStringSync();
    // a 由固定蓝改为主题 primary，深色下可读
    expect(src.contains('a: TextStyle(color: theme.colorScheme.primary)'), isTrue);
    // em/strong/del/tableHead 基于 body 派生，继承主题色
    for (final field in ['em', 'strong', 'del', 'tableHead']) {
      expect(
        RegExp('$field: body\\.copyWith\\(').hasMatch(src),
        isTrue,
        reason: '桥接 $field 未继承主题色',
      );
    }
    // 等宽函数基于原 p 派生，保留 color
    expect(src.contains('base.copyWith(p: body.copyWith(fontFamily: \'monospace\'))'), isTrue);
  });
}
