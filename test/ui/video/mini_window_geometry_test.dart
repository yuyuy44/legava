import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/ui/video/video_mini_window.dart';

/// 小窗几何计算（「悬浮窗」的跨平台页内实现）
///
/// 端上结论：pub 上的 PiP 方案要么仅 Android（floating / simple_pip_mode），
/// 要么（fl_pip）README 自述 iOS 后台黑屏且要求改 MainActivity 基类
/// —— 与本项目 audio_service 共享引擎冲突。故用页内小窗。
void main() {
  const bounds = Size(400, 800);

  test('尺寸按屏幕宽度比例计算，并保持 16:9', () {
    final size = MiniWindowGeometry.sizeFor(bounds);
    expect(size.width, closeTo(400 * 0.38, 0.01));
    expect(size.width / size.height, closeTo(16 / 9, 0.01));
  });

  test('传入竖屏视频的宽高比时按该比例计算', () {
    final size = MiniWindowGeometry.sizeFor(bounds, aspectRatio: 9 / 16);
    expect(size.width / size.height, closeTo(9 / 16, 0.01));
  });

  test('默认位置在右下角，且留出边距', () {
    final size = MiniWindowGeometry.sizeFor(bounds);
    final offset = MiniWindowGeometry.defaultOffset(size, bounds);
    expect(offset.dx + size.width, closeTo(bounds.width - 12, 0.01));
    expect(offset.dy + size.height, closeTo(bounds.height - 12, 0.01));
  });

  test('拖出屏幕时被钳制回可视区域', () {
    final size = MiniWindowGeometry.sizeFor(bounds);
    final clamped = MiniWindowGeometry.clampOffset(
      const Offset(-500, 99999),
      size,
      bounds,
    );
    expect(clamped.dx, 0);
    expect(clamped.dy, lessThanOrEqualTo(bounds.height - size.height));
    expect(clamped.dy, greaterThanOrEqualTo(0));
  });

  test('窗口比可用区域还宽时不会产生负坐标（只收敛超出的那一维）', () {
    final clamped = MiniWindowGeometry.clampOffset(
      const Offset(50, 50),
      const Size(600, 600),
      bounds,
    );
    // 宽度放不下 → dx 收敛到 0；高度还放得下 → dy 保持 50
    expect(clamped.dx, 0);
    expect(clamped.dy, 50);
  });
}
