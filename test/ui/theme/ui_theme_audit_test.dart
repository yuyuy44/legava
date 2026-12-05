// UI 审查回归：夜间模式硬编码灰阶改为主题色 + 日志列表补滚动条
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  String read(String p) => File(p).readAsStringSync();

  test('换源列表灰阶随主题', () {
    final src = read('lib/ui/book/changesource/change_chapter_source_adapter.dart');
    expect(src.contains('Colors.grey.shade'), isFalse);
    expect(src.contains('theme.colorScheme.onSurfaceVariant'), isTrue);
    expect(src.contains('theme.dividerColor'), isTrue);
  });

  test('封面占位随主题', () {
    for (final p in [
      'lib/ui/widget/image/cover_image_view.dart',
      'lib/ui/main/rss/rss_adapter.dart',
      'lib/ui/book/changecover/cover_adapter.dart',
    ]) {
      final src = read(p);
      expect(src.contains('Colors.grey[200]'), isFalse, reason: p);
      expect(src.contains('Colors.grey.shade200'), isFalse, reason: p);
      expect(src.contains('surfaceContainerHighest'), isTrue, reason: p);
    }
  });

  test('对话框边框与灰字随主题', () {
    for (final p in [
      'lib/ui/book/group/group_edit_dialog.dart',
      'lib/ui/association/verification_code_dialog.dart',
      'lib/ui/rss/favorites/rss_favorites_dialog.dart',
    ]) {
      expect(read(p).contains('Theme.of(context).dividerColor'), isTrue, reason: p);
    }
    expect(
      read('lib/ui/main/my/my_page.dart').contains('Colors.grey,'),
      isFalse,
    );
  });

  test('日志大列表带滚动条', () {
    for (final p in [
      'lib/ui/about/app_log_dialog.dart',
      'lib/ui/about/crash_logs_dialog.dart',
    ]) {
      final src = read(p);
      expect(src.contains('Scrollbar('), isTrue, reason: p);
      expect(src.contains('thumbVisibility: true'), isTrue, reason: p);
    }
  });
}
