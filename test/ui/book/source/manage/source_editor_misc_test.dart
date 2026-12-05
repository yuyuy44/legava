import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  String read(String path) => File(path).readAsStringSync();

  test('源编辑器选择菜单已本地化', () {
    final pubspec = read('pubspec.yaml');
    expect(pubspec.contains('path: third_party/code_forge'), isTrue);
    final menu = read('third_party/code_forge/lib/code_forge/code_area.dart');
    expect(menu.contains("'Cut'"), isFalse);
    expect(menu.contains("'Copy'"), isFalse);
    expect(menu.contains("'Paste'"), isFalse);
    expect(menu.contains("'Select All'"), isFalse);
    expect(
      menu.contains('MaterialLocalizations.of(context).cutButtonLabel'),
      isTrue,
    );
    expect(
      menu.contains('MaterialLocalizations.of(context).copyButtonLabel'),
      isTrue,
    );
    expect(
      menu.contains('MaterialLocalizations.of(context).pasteButtonLabel'),
      isTrue,
    );
    expect(
      menu.contains('MaterialLocalizations.of(context).selectAllButtonLabel'),
      isTrue,
    );
  });

  test('JS lint 复用 Rhino 箭头参数归一化且错误行稳定更新', () {
    final checker = read('lib/helpers/js_syntax_checker.dart');
    expect(checker.contains('normalizeArrowParams(code)'), isTrue);

    final codeView = read('lib/ui/widget/code/code_view.dart');
    expect(codeView.contains('void setErrorLine('), isTrue);
    expect(codeView.contains('final textChanged = text != _lastText'), isTrue);

    final adapter = read(
      'lib/ui/book/source/edit/book_source_edit_adapter.dart',
    );
    expect(adapter.contains('_scheduleSyntaxCheck('), isTrue);
    expect(adapter.contains('state?.setErrorLine('), isTrue);
  });

  test('鼠标聚焦不清除 CodeView 外部补全候选', () {
    final codeArea = read(
      'third_party/code_forge/lib/code_forge/code_area.dart',
    );
    expect(codeArea.contains('bool get _ownsSuggestions'), isTrue);
    expect(codeArea.contains('void _clearSuggestionsIfOwned()'), isTrue);
    expect(
      codeArea.contains(
        'controller.enableLocalSuggestions || lspConfig != null',
      ),
      isTrue,
    );
    expect(codeArea.contains('_clearSuggestionsIfOwned();'), isTrue);

    final codeView = read('lib/ui/widget/code/code_view.dart');
    expect(codeView.contains('enableLocalSuggestions: false'), isTrue);
  });

  test('书源校验完成后隐藏实时消息并用 URL Set 判断选中', () {
    final adapter = read('lib/ui/book/source/manage/book_source_adapter.dart');
    expect(adapter.contains('final debugMessage = Debug.isChecking'), isTrue);
    expect(
      adapter.contains('? (Debug.debugMessageMap[source.bookSourceUrl]'),
      isTrue,
    );

    final state = read('lib/ui/book/source/manage/book_source_view_model.dart');
    expect(state.contains('final Set<String> selectedSourceUrls'), isTrue);
    expect(
      state.contains('nextSelected.map((s) => s.bookSourceUrl).toSet()'),
      isTrue,
    );
    expect(state.contains('if (contains == selected) return;'), isTrue);

    final activity = read(
      'lib/ui/book/source/manage/book_source_activity.dart',
    );
    expect(
      activity.contains(
        'state.selectedSourceUrls.contains(source.bookSourceUrl)',
      ),
      isTrue,
    );
    expect(activity.contains('visibleSelectedSources'), isTrue);
  });

  test('大列表使用 SuperSliverList 且恢复标准滚动条', () {
    final list = read('lib/ui/widget/recycler/drag_select_touch_helper.dart');
    expect(list.contains('SuperSliverList.builder('), isTrue);
    expect(list.contains('SliverReorderableList('), isFalse);
    expect(list.contains('maxReorderableItems'), isFalse);
    expect(list.contains('List<RenderSliverMultiBoxAdaptor>'), isTrue);
    expect(list.contains('class _RowReorderHandle'), isTrue);
    expect(list.contains('DelayedMultiDragGestureRecognizer'), isTrue);
    expect(list.contains('prepareLightweightReorder('), isTrue);
    expect(list.contains('beginLightweightReorder('), isTrue);
    expect(list.contains('useExternalDragHandle'), isFalse);
    expect(list.contains('_LightweightReorderDrag'), isTrue);
    expect(list.contains('_moveReorderOverlay(globalPosition)'), isTrue);
    expect(list.contains('int? _reorderTargetIndex'), isTrue);
    expect(list.contains('AnimatedContainer('), isTrue);
    expect(list.contains('AnimatedOpacity('), isTrue);
    expect(list.contains('opacity: isDragged ? 0.65 : 1.0'), isTrue);
    expect(list.contains('OverlayEntry? _reorderOverlay'), isTrue);
    expect(list.contains('_createReorderOverlay('), isTrue);
    expect(list.contains('_moveReorderOverlay(Offset globalPosition)'), isTrue);
    expect(list.contains('toImageSync('), isTrue);
    expect(list.contains('RawImage('), isTrue);
    expect(list.contains('_reorderImage?.dispose()'), isTrue);
    expect(list.contains('final VoidCallback? onReorderCommit'), isTrue);
    expect(list.contains('widget.onReorderCommit?.call()'), isTrue);
    expect(list.contains('_nativeReorderInsertionIndex('), isTrue);
    expect(list.contains('itemMiddle <= proxyEnd'), isTrue);
    expect(list.contains('itemStart <= proxyStart'), isTrue);
    expect(
      list.contains('final clamped = adjusted.clamp(0, widget.itemCount - 1)'),
      isTrue,
    );

    final bookSource = read(
      'lib/ui/book/source/manage/book_source_view_model.dart',
    );
    expect(bookSource.contains('void previewOrder('), isTrue);
    expect(bookSource.contains('Future<void> persistOrder()'), isTrue);

    final rss = read('lib/ui/rss/source/manage/rss_source_activity.dart');
    expect(rss.contains('void _previewReorder('), isTrue);
    expect(rss.contains('Future<void> _persistReorder()'), isTrue);

    final bookshelf = read('lib/ui/book/manage/bookshelf_manage_activity.dart');
    expect(bookshelf.contains('void _previewReorder('), isTrue);
    expect(bookshelf.contains('Future<void> _persistReorder()'), isTrue);
    expect(
      !list.contains('findChildIndexCallback: widget.keyBuilder == null'),
      isTrue,
    );
    final compactSwitch = read('lib/ui/widget/compact_source_switch.dart');
    expect(compactSwitch.contains('width: 50'), isTrue);
    expect(compactSwitch.contains('FittedBox('), isTrue);

    for (final path in [
      'lib/ui/book/source/manage/book_source_adapter.dart',
      'lib/ui/rss/source/manage/rss_source_item.dart',
      'lib/ui/book/toc/rule/txt_toc_rule_adapter.dart',
    ]) {
      final item = read(path);
      expect(item.contains('Checkbox('), isTrue);
      expect(item.contains('onSelectionChanged?.call'), isTrue);
      expect(item.contains('onChanged: (_) {}'), isFalse);
      expect(item.contains('width: 36'), isTrue);
      expect(item.contains('Icons.drag_handle'), isFalse);
      expect(item.contains('onLongPress'), isFalse);
    }

    final sourceActivity = read(
      'lib/ui/book/source/manage/book_source_activity.dart',
    );
    expect(sourceActivity.contains('SelectActionBar('), isTrue);
    expect(sourceActivity.contains('visibleSelectedSources'), isTrue);
    expect(sourceActivity.contains('isMultiSelectMode'), isFalse);

    final sourceMenu = read(
      'lib/ui/book/source/manage/book_source_activity.dart',
    );
    expect(sourceMenu.contains("label: 'sort_desc'"), isTrue);
    expect(sourceMenu.contains("labelKey: 'sort_manual'"), isTrue);
    expect(sourceMenu.contains("labelKey: 'sort_auto'"), isTrue);
    expect(sourceMenu.contains("labelKey: 'sort_by_url'"), isTrue);
    expect(sourceMenu.contains("labelKey: 'is_enabled'"), isTrue);
    expect(
      sourceMenu.contains("child: Text('no_group'.getString(context))"),
      isTrue,
    );
    expect(sourceMenu.contains('_checkStatusFilterValues'), isTrue);
    expect(sourceMenu.contains('setCheckStatusFilter('), isTrue);

    final sourceParts = read(
      'lib/ui/book/source/manage/book_source_activity_parts.dart',
    );
    expect(
      sourceParts.indexOf('Icons.delete') < sourceParts.indexOf('启用/禁用发现'),
      isTrue,
    );

    final sourceState = read(
      'lib/ui/book/source/manage/book_source_view_model.dart',
    );
    expect(
      sourceState.contains(
        'sortType == BookSourceSort.defaultSort && !showSourceHost',
      ),
      isTrue,
    );
    expect(sourceState.contains('checkStatusFilter'), isTrue);
    expect(sourceState.contains('visibleSelectedSources'), isTrue);
    expect(sourceState.contains('renameGroupExact'), isTrue);
    expect(sourceState.contains('flowSearchWithCheckDetail'), isTrue);
    expect(sourceState.contains('getSourceHostKey'), isTrue);

    final rssState = read(
      'lib/ui/rss/source/manage/rss_source_view_model.dart',
    );
    expect(rssState.contains('renameGroupExact'), isTrue);

    final dao = read('lib/data/dao/book_source_dao.dart');
    expect(dao.contains('flowSearchWithCheckDetail'), isTrue);

    final txtState = read('lib/ui/book/toc/rule/txt_toc_rule_view_model.dart');
    expect(txtState.contains('previewReorder'), isTrue);
    expect(txtState.contains('persistReorder'), isTrue);
    expect(txtState.contains('removedIds'), isTrue);

    final app = read('lib/legava_app.dart');
    expect(app.contains('ThrottledScrollBehavior'), isFalse);
    expect(app.contains('scrollBehavior:'), isFalse);
  });
}
