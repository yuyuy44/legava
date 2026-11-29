import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 拖拽多选按上游 Mode.ToggleAndReverse 对齐：
/// 起拖项已选中 → 整段取消；起拖项未选中 → 整段选中。
void main() {
  late String helper;

  setUpAll(() {
    helper = File('lib/ui/widget/recycler/drag_select_touch_helper.dart')
        .readAsStringSync();
  });

  test('起拖状态决定整段选择目标', () {
    expect(helper.contains('_firstWasSelected'), isTrue);
    expect(helper.contains('_selectionTarget'), isTrue);
    expect(
      helper.contains(
        '_selectionTarget = isToggleMode ? !_firstWasSelected : true',
      ),
      isTrue,
    );
    expect(
      helper.contains('onSelectChange(position, _selectionTarget)'),
      isTrue,
    );
  });

  test('起拖位置在按下时记录，不取移动后的位置', () {
    expect(helper.contains('_potentialDragStartIndex'), isTrue);
    expect(helper.contains('_potentialDragStartIndex = index'), isTrue);
    expect(helper.contains('_activeDragSelect(index);'), isTrue);
  });

  test('增量选择算法保留 lastReal 状态', () {
    final classStart = helper.indexOf(
      'class DragSelectReorderableListViewState',
    );
    expect(classStart, greaterThan(0));
    final body = helper.substring(classStart);
    expect(body.contains('int _lastRealStart = _noPosition;'), isTrue);
    expect(body.contains('int _lastRealEnd = _noPosition;'), isTrue);
    expect(body.contains('newEnd - newStart == 1'), isTrue);
    expect(body.contains('_lastRealStart = _noPosition;'), isTrue);
  });

  test('旧高级回调抽象与未使用列表实现已删除', () {
    expect(
      helper.contains('abstract class AdvanceDragSelectCallback'),
      isFalse,
    );
    expect(helper.contains('class DragSelectListView'), isFalse);
  });
}
