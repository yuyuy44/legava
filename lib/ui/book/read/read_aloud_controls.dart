import 'package:material_ui/material_ui.dart';

import 'package:legava/helpers/config/app_config.dart';

import '../audio/cover_rotation_widget.dart';

/// 朗读播放控件：跟随朗读时悬浮显示的播放/暂停圆钮
///
/// 对应上游 ReadAloudControls 一套播放控件设置：圆钮消费尺寸、背景不透明度、
/// 是否显示暂停按钮；拖动由 [onDragDelta] 转发给父级（父级持有位置并做
/// 贴边吸附与持久化），因为 Positioned 必须是 Stack 的直接子级。
class ReadAloudControls extends StatelessWidget {
  /// 是否正在朗读
  final bool isPlaying;

  /// 点击圆钮（播放/暂停切换）
  final VoidCallback onTogglePlay;

  /// 长按圆钮（上游为长按停止朗读）
  final VoidCallback? onLongPress;

  /// 拖动增量；为 null 表示不允许拖动（readAloudControlsDrag 关闭）
  final void Function(Offset delta)? onDragDelta;

  /// 拖动结束（父级据此吸附并写回位置）
  final VoidCallback? onDragEnd;

  /// 封面/标题（质感视效下显示圆形封面）
  final String? coverUrl;
  final String? title;
  final String? author;

  /// 点击圆形封面进入沉浸听书页（可选）
  final VoidCallback? onOpenImmersive;

  const ReadAloudControls({
    super.key,
    required this.isPlaying,
    required this.onTogglePlay,
    this.onLongPress,
    this.onDragDelta,
    this.onDragEnd,
    this.coverUrl,
    this.title,
    this.author,
    this.onOpenImmersive,
  });

  /// 是否已有保存的位置（-1 表示未设置）
  /// 清掉保存的位置（对应上游 reveal(resetPosition = true)）
  static void clearSavedPosition() {
    AppConfig.instance.readAloudControlsX = -1;
    AppConfig.instance.readAloudControlsY = -1;
  }

  static bool get hasSavedPosition =>
      AppConfig.instance.readAloudControlsX >= 0 &&
      AppConfig.instance.readAloudControlsY >= 0;

  /// 贴边留白
  static const double margin = 16.0;

  @override
  Widget build(BuildContext context) {
    // 上游是横条形态（view_read_aloud_float_bar.xml）：宽度与高度分别可配，
    // 跟随朗读时条内只显示暂停按钮
    final width = AppConfig.instance.readAloudControlsWidth.toDouble();
    final height = AppConfig.instance.readAloudControlsSize.toDouble();
    // 配置是 0~100 的百分比
    final opacity = AppConfig.instance.readAloudControlsOpacity / 100.0;
    final showPause = AppConfig.instance.readAloudControlsPause;
    final theme = Theme.of(context);
    final radius = BorderRadius.circular(height / 2);

    // 质感视效开启：朗读控件收拢为圆形封面胶囊，可展开为长条
    // （对应上游 ReadAloudControls 12/31 焕新）
    if (AppConfig.instance.qualityVisual) {
      final size = height.clamp(48.0, 72.0);
      return GestureDetector(
        onPanUpdate: onDragDelta == null
            ? null
            : (details) => onDragDelta!(details.delta),
        onPanEnd: onDragDelta == null ? null : (_) => onDragEnd?.call(),
        child: Opacity(
          opacity: opacity.clamp(0.0, 1.0),
          child: Material(
            color: theme.colorScheme.surfaceContainerHighest,
            elevation: 4,
            shape: const CircleBorder(),
            child: SizedBox(
              width: size,
              height: size,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  RotatingCover(
                    coverUrl: coverUrl,
                    title: title,
                    author: author,
                    isPlaying: isPlaying,
                    size: size - 8,
                  ),
                  Positioned.fill(
                    child: Material(
                      color: Colors.transparent,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: onTogglePlay,
                        onLongPress: onLongPress,
                        child: Icon(
                          showPause
                              ? (isPlaying ? Icons.pause : Icons.play_arrow)
                              : Icons.play_arrow,
                          size: size * 0.42,
                          color: Colors.white.withValues(alpha: 0.9),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return GestureDetector(
      // 仅允许拖动时接管平移手势，否则点击直接交给控件
      onPanUpdate: onDragDelta == null
          ? null
          : (details) => onDragDelta!(details.delta),
      onPanEnd: onDragDelta == null ? null : (_) => onDragEnd?.call(),
      child: Opacity(
        opacity: opacity.clamp(0.0, 1.0),
        child: Material(
          color: theme.colorScheme.surfaceContainerHighest,
          elevation: 4,
          borderRadius: radius,
          child: SizedBox(
            width: width,
            height: height,
            child: InkWell(
              customBorder: RoundedRectangleBorder(borderRadius: radius),
              onTap: onTogglePlay,
              onLongPress: onLongPress,
              child: Icon(
                // 不显示暂停按钮时始终呈现播放态
                showPause
                    ? (isPlaying ? Icons.pause : Icons.play_arrow)
                    : Icons.play_arrow,
                size: height * 0.5,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
