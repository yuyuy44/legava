/// 视频小窗（「悬浮窗」的跨平台实现）
///
/// 上游 `VideoPlay.defaultFloatWindow` 在 Android 上是**系统级悬浮窗**
/// （Service + SYSTEM_ALERT_WINDOW），iOS 没有等价能力。
/// pub 上能跨端的方案只有 PiP（`fl_pip` / `simple_pip_mode` 等），实测：
///
/// | 包 | 平台 | 结论 |
/// |---|---|---|
/// | `floating` 6.0.0 | 仅 Android | 不跨端 |
/// | `simple_pip_mode` 1.1.0 | 仅 Android | 不跨端 |
/// | `fl_pip` 3.2.3 | Android + iOS | README 自述 **iOS 后台会停止渲染/黑屏**；
///   且要求 `MainActivity` 改为继承 `FlPiPActivity` —— 与本项目
///   `MainActivity` 覆写 `provideFlutterEngine`（audio_service 共享引擎）
///   冲突，风险高 |
/// | `better_native_video_player` | Android + iOS | 自带播放器，会替换掉
///   现有 `video_player + media_kit` 后端 |
///
/// 因此这里实现**页内小窗**：三端一致、零原生依赖，行为上等价于
/// 「缩小到角落继续播放」，并且可拖动/可还原。真正的系统级悬浮窗
/// （浮在其它 App 之上）留作后续原生增强。
library;

import 'package:material_ui/material_ui.dart';

/// 小窗位置/尺寸计算（纯函数，便于单测）
class MiniWindowGeometry {
  const MiniWindowGeometry._();

  /// 小窗宽度占屏幕宽度的比例（与上游浮窗观感接近）
  static const double widthFactor = 0.38;

  /// 与屏幕边缘的留白
  static const double margin = 12;

  /// 根据可用区域计算小窗尺寸（16:9）
  static Size sizeFor(Size bounds, {double aspectRatio = 16 / 9}) {
    final width = bounds.width * widthFactor;
    return Size(width, width / (aspectRatio <= 0 ? 16 / 9 : aspectRatio));
  }

  /// 把位置钳制在可用区域内（拖动/旋转屏幕后都不会跑到屏幕外）
  static Offset clampOffset(Offset offset, Size windowSize, Size bounds) {
    final maxX = (bounds.width - windowSize.width - margin).clamp(
      0.0,
      double.infinity,
    );
    final maxY = (bounds.height - windowSize.height - margin).clamp(
      0.0,
      double.infinity,
    );
    return Offset(offset.dx.clamp(0.0, maxX), offset.dy.clamp(0.0, maxY));
  }

  /// 默认位置：右下角
  static Offset defaultOffset(Size windowSize, Size bounds) {
    return clampOffset(
      Offset(
        bounds.width - windowSize.width - margin,
        bounds.height - windowSize.height - margin,
      ),
      windowSize,
      bounds,
    );
  }
}

/// 可拖动的小窗容器
class VideoMiniWindow extends StatelessWidget {
  const VideoMiniWindow({
    super.key,
    required this.child,
    required this.offset,
    required this.size,
    required this.bounds,
    required this.onMove,
    required this.onRestore,
    required this.onClose,
  });

  final Widget child;
  final Offset offset;
  final Size size;

  /// 可用区域（一般为屏幕尺寸）
  final Size bounds;
  final ValueChanged<Offset> onMove;

  /// 还原为大屏
  final VoidCallback onRestore;

  /// 关闭小窗（停止播放并退出）
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: offset.dx,
      top: offset.dy,
      child: GestureDetector(
        onPanUpdate: (details) {
          onMove(
            MiniWindowGeometry.clampOffset(
              offset + details.delta,
              size,
              bounds,
            ),
          );
        },
        child: SizedBox(
          width: size.width,
          height: size.height,
          child: Material(
            color: Colors.black,
            elevation: 8,
            borderRadius: BorderRadius.circular(8),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              fit: StackFit.expand,
              children: [
                child,
                // 还原（点画面即还原，符合直觉）
                Positioned.fill(
                  child: GestureDetector(
                    onTap: onRestore,
                    behavior: HitTestBehavior.translucent,
                    child: const SizedBox.shrink(),
                  ),
                ),
                Positioned(
                  right: 2,
                  top: 2,
                  child: Row(
                    children: [
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        iconSize: 16,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 24,
                          minHeight: 24,
                        ),
                        icon: const Icon(Icons.close, color: Colors.white),
                        onPressed: onClose,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
