import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 探索结论落地 P1：登录长按/字段错误、批注拖拽、预览 @js:、紧凑列表
void main() {
  test('v1 登录按钮注入 isLongClick', () {
    final src = File('lib/ui/login/source_login_dialog.dart')
        .readAsStringSync();
    expect(src.contains('bool isLongClick = false'), isTrue);
    expect(src.contains('onLongPress: () => longPressed = true'), isTrue);
    expect(src.contains("var isLongClick = \$isLongClick;"), isTrue);
  });

  test('v2 错误挂到字段 errorText 且有兜底', () {
    final src = File('lib/ui/login/source_login_v2_dialog.dart')
        .readAsStringSync();
    expect(src.contains('_v2FieldErrors'), isTrue);
    expect(src.contains('errorText:'), isTrue);
    expect(src.contains('_showV2Toast(entry.value)'), isTrue);
  });

  test('批注规则可拖拽排序且分组筛选时禁用', () {
    final page = File('lib/ui/highlight/highlight_rule_page.dart')
        .readAsStringSync();
    expect(page.contains('DragSelectReorderableListView('), isTrue);
    expect(page.contains('_groupFilter.isEmpty'), isTrue);
    expect(page.contains('onReorder:'), isTrue);

    final vm = File('lib/ui/highlight/highlight_rule_view_model.dart')
        .readAsStringSync();
    expect(vm.contains('Future<void> reorder('), isTrue);
    expect(vm.contains('reordered.insert(to, moved)'), isTrue);
  });

  test('替换预览支持 @js: 与错误枚举', () {
    final src = File('lib/models/replace/replace_preview.dart')
        .readAsStringSync();
    for (final e in ['contextUnavailable', 'jsEvaluation']) {
      expect(src.contains(e), isTrue, reason: '缺错误枚举 $e');
    }
    expect(src.contains("startsWith('@js:')"), isTrue);
    expect(src.contains('RegexExtensions.replaceWithTimeout('), isTrue);

    final dialog = File('lib/ui/replace/edit/replace_preview_dialog.dart')
        .readAsStringSync();
    expect(dialog.contains('replace_preview_context_unavailable'), isTrue);
    expect(dialog.contains('replace_preview_js_error'), isTrue);
  });

  test('书架新增紧凑列表（值5）', () {
    final frag = File('lib/ui/main/bookshelf/style1/books/books_fragment.dart')
        .readAsStringSync();
    expect(frag.contains('compactList'), isTrue);
    expect(
      frag.contains('compact: widget.style == BookshelfStyle.compactList'),
      isTrue,
    );

    final adapter = File(
      'lib/ui/main/bookshelf/style1/books/books_adapter_list.dart',
    ).readAsStringSync();
    expect(adapter.contains('final bool compact'), isTrue);
    expect(adapter.contains('widget.compact ? 48 : 66'), isTrue);

    final base = File('lib/ui/main/bookshelf/base_bookshelf_fragment.dart')
        .readAsStringSync();
    expect(base.contains('bookshelfLayout > 5'), isTrue);
    expect(base.contains("value: 5"), isTrue);
  });

  test('8 语言含新增文案', () {
    for (final lang in ['zh', 'zh_TW', 'zh_HK', 'en', 'ja', 'pt', 'es', 'vi']) {
      final s = File('assets/i18n/$lang.json').readAsStringSync();
      for (final key in [
        'layout_compact',
        'replace_preview_js_error',
        'replace_preview_context_unavailable',
      ]) {
        expect(s.contains('"$key"'), isTrue, reason: '$lang 缺 $key');
      }
    }
  });
}
