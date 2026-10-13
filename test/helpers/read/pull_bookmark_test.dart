import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/read/pull_bookmark.dart';

void main() {
  group('手势判定', () {
    test('向下位移不超过 touchSlop 时不算下拉', () {
      expect(
        classifyPullBookmarkGesture(
          deltaX: 0,
          deltaY: 5,
          touchSlop: 8,
          triggerDistance: 60,
        ),
        PullBookmarkGestureState.none,
      );
    });

    test('横向位移更大时不算下拉（避免与翻页冲突）', () {
      expect(
        classifyPullBookmarkGesture(
          deltaX: 40,
          deltaY: 20,
          touchSlop: 8,
          triggerDistance: 60,
        ),
        PullBookmarkGestureState.none,
      );
    });

    test('向下但没到触发距离 → pulling', () {
      expect(
        classifyPullBookmarkGesture(
          deltaX: 2,
          deltaY: 30,
          touchSlop: 8,
          triggerDistance: 60,
        ),
        PullBookmarkGestureState.pulling,
      );
    });

    test('达到触发距离 → ready', () {
      expect(
        classifyPullBookmarkGesture(
          deltaX: 2,
          deltaY: 60,
          touchSlop: 8,
          triggerDistance: 60,
        ),
        PullBookmarkGestureState.ready,
      );
    });

    test('向上滑不算下拉', () {
      expect(
        classifyPullBookmarkGesture(
          deltaX: 0,
          deltaY: -50,
          touchSlop: 8,
          triggerDistance: 60,
        ),
        PullBookmarkGestureState.none,
      );
    });
  });

  group('触发距离', () {
    test('配置为 0 时用默认值 touchSlop * 6', () {
      expect(resolvePullBookmarkDistance(0, 10), 60);
    });

    test('配置大于 0 时用配置值', () {
      expect(resolvePullBookmarkDistance(120, 10), 120);
    });

    test('负值也按"未配置"处理', () {
      expect(resolvePullBookmarkDistance(-5, 10), 60);
    });
  });

  group('页面跟随偏移', () {
    test('取位移的一半', () {
      expect(resolvePullBookmarkPageOffset(80, 1000), 40);
    });

    test('不超过视口高度的 35%', () {
      expect(resolvePullBookmarkPageOffset(2000, 1000), 350);
    });

    test('向上为 0', () {
      expect(resolvePullBookmarkPageOffset(-100, 1000), 0);
    });
  });
}
