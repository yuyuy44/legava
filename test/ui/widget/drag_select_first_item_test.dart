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
}
