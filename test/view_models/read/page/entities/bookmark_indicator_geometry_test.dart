import 'package:flutter_test/flutter_test.dart';
import 'package:legava/view_models/read/page/entities/bookmark_indicator_geometry.dart';

void main() {
  test('marginRight 是根内边距 + header 内边距 - 图标内边距', () {
    expect(
      BookmarkIndicatorGeometry.marginRight(24, 8, 4),
      28,
    );
  });

  test('marginRight 允许为负（图标内边距更大时）', () {
    // 原项目不做钳制，直接返回差值；调用方据此调整布局
    expect(BookmarkIndicatorGeometry.marginRight(4, 4, 16), -8);
  });

  test('top 与基线对齐：baseline - height + paddingBottom', () {
    expect(BookmarkIndicatorGeometry.top(60, 20, 6, 0), 46);
  });

  test('top 不小于 minTop', () {
    // 图标比基线位置还高时，会被 minTop 兜住，避免被状态栏切掉
    expect(BookmarkIndicatorGeometry.top(10, 30, 0, 12), 12);
  });

  test('top 恰好等于 minTop 时不改写', () {
    expect(BookmarkIndicatorGeometry.top(40, 20, 0, 20), 20);
  });
}
