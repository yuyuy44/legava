import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 订阅源管理页复用公共拖拽选择列表，并与书源列表项结构一致。
void main() {
  late String activity;
  late String item;
  late String bookItem;

  setUpAll(() {
    activity = File('lib/ui/rss/source/manage/rss_source_activity.dart')
        .readAsStringSync();
    item = File('lib/ui/rss/source/manage/rss_source_item.dart')
        .readAsStringSync();
    bookItem = File('lib/ui/book/source/manage/book_source_adapter.dart')
        .readAsStringSync();
  });

  test('列表使用公共拖拽选择列表', () {
    expect(activity.contains('DragSelectReorderableListView('), isTrue);
    expect(activity.contains('slideAreaLeft: 16'), isTrue);
    expect(activity.contains('slideAreaRight: 50'), isTrue);
    expect(activity.contains('RssSourceItem('), isTrue);
    expect(activity.contains('SelectActionBar('), isTrue);
    expect(activity.contains('useExternalDragHandle'), isFalse);
    expect(activity.contains('ReorderableDragStartListener('), isFalse);
  });

  test('列表项与书源项共享标题复选框结构', () {
    for (final token in [
      'IntrinsicHeight(',
      'Checkbox(',
      'onSelectionChanged?.call',
      'Expanded(',
      'InkWell(',
      'CompactSourceSwitch(',
    ]) {
      expect(item.contains(token), isTrue, reason: '订阅源项缺少 $token');
      expect(bookItem.contains(token), isTrue, reason: '书源模板本身不含 $token');
    }
  });

  test('选择语义与书源页一致：设置语义 + 独立编辑按钮', () {
    expect(activity.contains('onSelectChange: _handleSelectChange'), isTrue);
    expect(
      activity.contains('onEdit: () => unawaited(_navigateToEdit'),
      isTrue,
    );
    expect(item.contains('onMenuSelected?.call(value)'), isTrue);
    expect(activity.contains('_onItemMenuSelected(value, source)'), isTrue);
  });
}
