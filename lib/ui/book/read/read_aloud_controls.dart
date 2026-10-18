import 'package:flutter/material.dart';

import 'package:legava/helpers/config/app_config.dart';

/// 朗读播放控件：跟随朗读时悬浮显示的播放/暂停圆钮
///
/// 对应上游 ReadAloudControls 一套播放控件设置；配置项（尺寸、背景不透明度、
/// 是否显示暂停按钮）此前已铺好，这里负责消费它们渲染出来。
///
/// 拖动换位与边界吸附尚未接入（需 StatefulWidget 与位置持久化），
/// 当前按 [AppConfig.readAloudControlsX/Y] 记录的位置摆放。
class ReadAloudControls extends StatelessWidget {
  /// 是否正在朗读
  final bool isPlaying;

  /// 点击圆钮（播放/暂停切换）
  final VoidCallback onTogglePlay;

  /// 长按圆钮（上游为长按停止朗读）
  final VoidCallback? onLongPress;

  const ReadAloudControls({
    super.key,
    required this.isPlaying,
    required this.onTogglePlay,
    this.onLongPress,
  });

  /// 是否已配置过位置（-1 表示未设置，由调用方决定默认位置）
  static bool get hasSavedPosition =>
      AppConfig.instance.readAloudControlsX >= 0 &&
      AppConfig.instance.readAloudControlsY >= 0;

  @override
  Widget build(BuildContext context) {
    final size = AppConfig.instance.readAloudControlsSize.toDouble();
    // 配置是 0~100 的百分比
    final opacity = AppConfig.instance.readAloudControlsOpacity / 100.0;
    final showPause = AppConfig.instance.readAloudControlsPause;
    final theme = Theme.of(context);

    return Opacity(
      opacity: opacity.clamp(0.0, 1.0),
      child: Material(
        color: theme.colorScheme.surfaceContainerHighest,
        elevation: 4,
        shape: const CircleBorder(),
        child: SizedBox(
          width: size,
          height: size,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTogglePlay,
            onLongPress: onLongPress,
            child: Icon(
              // 不显示暂停按钮时始终呈现播放态
              showPause
                  ? (isPlaying ? Icons.pause : Icons.play_arrow)
                  : Icons.play_arrow,
              size: size * 0.5,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}
