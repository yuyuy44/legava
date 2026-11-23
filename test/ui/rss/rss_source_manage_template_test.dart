import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 订阅源管理页必须复用书源管理页的拖拽多选模板：
/// useExternalDragHandle 区域分离 + IntrinsicHeight/Row(stretch) +
/// 左侧 64dp 拖拽手柄（按下即拖）/复选框 + Expanded(InkWell) 其余区域，
/// 避免整项 listener 与多选手势争抢导致拖拽卡死/空指针。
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

  test('列表使用与书源页一致的 DragSelectReorderableListView 配置', () {
    expect(activity.contains('DragSelectReorderableListView('), isTrue);
    expect(activity.contains('useExternalDragHandle: true'), isTrue);
    expect(activity.contains('DragSelectConfig(slideAreaLeft: 16'), isTrue);
    expect(activity.contains('allowDragInSlide: true'), isTrue);
    expect(activity.contains('RssSourceItem('), isTrue);
    // 不再有旧的整项 ListTile 构建方式
    expect(activity.contains('return ListTile('), isFalse);
    expect(activity.contains('ReorderableDragStartListener('), isFalse);
  });

  test('列表项与书源项共享区域分离结构', () {
    for (final token in [
      'IntrinsicHeight(',
      'CrossAxisAlignment.stretch',
      'ReorderableDragStartListener(',
      'width: 64',
      'Expanded(',
      'InkWell(',
      'onLongPress: onLongPress',
    ]) {
      expect(item.contains(token), isTrue, reason: '订阅源项缺少 $token');
      expect(
        bookItem.contains(token),
        isTrue,
        reason: '书源模板本身不含 $token，测试断言需更新',
      );
    }
  });

  test('多选语义与书源页一致：设置语义 + 编辑/切换分流', () {
    // onSelectChange 走 _handleSelectChange（设置为指定状态）
    expect(activity.contains('onSelectChange: _handleSelectChange'), isTrue);
    // 点主体：多选切换，否则进编辑
    expect(activity.contains('if (_selectedSourceUrls.isNotEmpty)'), isTrue);
    expect(activity.contains('_navigateToEdit(source.sourceUrl)'), isTrue);
    // 更多菜单 value 不丢失
    expect(item.contains('onMenuSelected?.call(value)'), isTrue);
    expect(activity.contains('_onItemMenuSelected(value, source)'), isTrue);
  });
}
