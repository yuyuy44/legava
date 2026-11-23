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

  test('方案A 增量选择算法对齐上游（lastReal + onSelectStart）', () {
    final classStart = helper.indexOf(
      'class DragSelectReorderableListViewState',
    );
    expect(classStart, greaterThan(0));
    final body = helper.substring(classStart);

    // 上游 mLastRealStart/mLastRealEnd 是增量算法核心状态
    expect(body.contains('int _lastRealStart = _noPosition;'), isTrue);
    expect(body.contains('int _lastRealEnd = _noPosition;'), isTrue);
    expect(body.contains('_lastRealStart = newStart;'), isTrue);
    expect(body.contains('_lastRealEnd = newEnd;'), isTrue);

    // 上游 activeSelect() 调 onSelectStart(position)
    final activate = body.indexOf('void _activeDragSelect(int position)');
    final activateEnd = body.indexOf('void _selectFirstItem', activate);
    expect(
      body
          .substring(activate, activateEnd)
          .contains('widget.callback.onMultiSelectStart(position)'),
      isTrue,
      reason: '激活拖拽态未回调 onMultiSelectStart',
    );

    // AdvanceCallback.onSelectStart(start) 用起拖位置而非硬编码第 0 项
    final advClass = helper.indexOf('abstract class AdvanceDragSelectCallback');
    final advStart = helper.indexOf(
      'void onMultiSelectStart([int? start])',
      advClass,
    );
    expect(advStart, greaterThan(0));
    expect(
      helper
          .substring(advStart, advStart + 300)
          .contains('getItemId(start ?? 0)'),
      isTrue,
      reason: 'firstWasSelected 必须按起拖位置判断',
    );

    // 相邻两项特殊处理（上游 newEnd - newStart == 1）
    expect(body.contains('newEnd - newStart == 1'), isTrue);
    // 结束回调里重置 lastReal（上游 selectFinished）
    final end = body.indexOf('widget.callback.onMultiSelectEnd()', activate);
    expect(
      body
          .substring(activate, end + 40)
          .contains('_lastRealStart = _noPosition'),
      isTrue,
    );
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
