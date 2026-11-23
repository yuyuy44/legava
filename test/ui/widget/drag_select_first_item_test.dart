import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 拖拽多选的起始项必须固定「设为选中」，对齐上游
/// DragSelectTouchHelper.selectFirstItem 的 `onSelectChange(position, true)`。
///
/// 之前按 toggleAndReverse 模式传 `!isSelected`，导致从已选中项起拖时
/// 第一项被取消，而后续范围项仍正常选中（用户实测问题）。
void main() {
  late String helper;

  setUpAll(() {
    helper = File('lib/ui/widget/recycler/drag_select_touch_helper.dart')
        .readAsStringSync();
  });

  test('selectFirstItem 固定传 true，不按模式 toggle 起始项', () {
    final start = helper.indexOf('void _selectFirstItem(int position)');
    expect(start, greaterThan(0));
    final end = helper.indexOf('/// 更新选择范围', start);
    final body = helper.substring(start, end);

    expect(body.contains('onSelectChange(position, true)'), isTrue);
    expect(body.contains('!isSelected'), isFalse);
    expect(body.contains('switch (widget.config.mode)'), isFalse);
  });

  test('注释说明起始项不参与 toggle 语义', () {
    final start = helper.indexOf('void _selectFirstItem(int position)');
    // 注释块有多行，取方法前一段即可（够覆盖整块注释）
    final comment = helper.substring(start - 600, start);
    expect(comment.contains('selectFirstItem'), isTrue);
    expect(comment.contains('起始项'), isTrue);
  });

  test('长按进入多选后立即激活拖拽态（不松手可续拖）', () {
    // helper 暴露公开激活方法与公开 State（供 GlobalKey 调用）
    expect(helper.contains('void activateDragSelect(int position)'), isTrue);
    expect(helper.contains('class DragSelectReorderableListViewState'), isTrue);

    // 书源/订阅源两页都持有 GlobalKey 并在长按回调里激活
    for (final path in [
      'lib/ui/book/source/manage/book_source_activity.dart',
      'lib/ui/rss/source/manage/rss_source_activity.dart',
    ]) {
      final src = File(path).readAsStringSync();
      expect(
        src.contains('GlobalKey<DragSelectReorderableListViewState>'),
        isTrue,
        reason: '$path 未持有拖拽选择 State key',
      );
      expect(src.contains('key: _dragSelectKey'), isTrue, reason: path);
      expect(
        src.contains('_dragSelectKey.currentState?.activateDragSelect(index)'),
        isTrue,
        reason: '$path 长按后未激活拖拽态，无法不松手续拖',
      );
    }
  });
}
