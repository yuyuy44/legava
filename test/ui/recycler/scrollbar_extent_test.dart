// iOS滚动条拖到底空白：按包作者推荐用 ScrollConfiguration 绕开 Cupertino overscroll
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  String read(String p) => File(p).readAsStringSync();

  test('公共拖拽列表带常驻滚动条', () {
    final src = read('lib/ui/widget/recycler/drag_select_touch_helper.dart');
    expect(src.contains('Scrollbar('), isTrue);
    expect(src.contains('thumbVisibility: true'), isTrue);
  });

  test('按包作者推荐配置 SuperList 滚动行为', () {
    final src = read('lib/ui/widget/recycler/drag_select_touch_helper.dart');
    expect(src.contains('ScrollConfiguration('), isTrue);
    expect(src.contains('behavior: const _SuperListScrollBehavior()'), isTrue);
    final start = src.indexOf('class _SuperListScrollBehavior');
    final body = src.substring(start, start + 600);
    expect(body.contains('extends ScrollBehavior'), isTrue);
    expect(body.contains('SuperRangeMaintainingScrollPhysics'), isTrue);
    // iOS 强制 macOS 绕开 CupertinoScrollbar 的 overscroll bug
    expect(body.contains('TargetPlatform.iOS'), isTrue);
    expect(body.contains('TargetPlatform.macOS'), isTrue);
  });

  test('不使用估算高度预计算（上次不完整的修复已撤销）', () {
    final src = read('lib/ui/widget/recycler/drag_select_touch_helper.dart');
    expect(src.contains('extentPrecalculationPolicy'), isFalse);
  });
}
