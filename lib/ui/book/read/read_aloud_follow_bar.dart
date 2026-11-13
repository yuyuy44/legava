import 'package:material_ui/material_ui.dart';
import 'package:legava/utils/app_i18n.dart';

/// 朗读位置脱离后的快捷操作条
///
/// 对应原项目 ViewReadAloudFloatBar 的后两个按钮（llBackToSpeech / llReadFromHere）：
/// 关闭「手动翻页跟随朗读」后手动翻页，朗读会与显示页脱离，此时浮出本条，
/// 提供「回到朗读位置」（不打断朗读，把显示页跳回朗读处并恢复跟随）与
/// 「从本页朗读」（从当前显示页重新起读）两个入口。
///
/// 上游还有拖动换位 / 不透明度 / 自动隐藏 / 尺寸（ReadAloudControlsDialog）等
/// 一套播放控件设置，属于另一项计划（朗读播放控件设置），本条先只做这两个按钮。
class ReadAloudFollowBar extends StatelessWidget {
  final VoidCallback onBackToSpeakingPosition;
  final VoidCallback onReadFromHere;

  const ReadAloudFollowBar({
    super.key,
    required this.onBackToSpeakingPosition,
    required this.onReadFromHere,
  });

  /// 是否显示脱离跟随后的快捷操作条
  ///
  /// 对应原项目 ReadAloudBarVisibility.shouldShow 的 positionEnabled 分支：
  /// 朗读运行中、**未**跟随显示页、菜单不可见时才需要「回位/从本页读」。
  /// （following 时上游显示的是暂停小按钮，属「朗读播放控件设置」另一项。）
  ///
  /// [positionEnabled] 对应设置项「显示回位操作条」，关闭后不再浮出本条。
  static bool shouldShow({
    required bool isRun,
    required bool following,
    required bool menuVisible,
    bool positionEnabled = true,
  }) => positionEnabled && isRun && !following && !menuVisible;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // 跟随底部背景色（用 surface 容器色，与原项目 bottomBackground 同源）
    final bg = theme.colorScheme.surfaceContainerHighest;
    final fg = theme.colorScheme.onSurfaceVariant;

    return Material(
      color: bg,
      elevation: 4,
      borderRadius: BorderRadius.circular(24),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _BarButton(
              icon: Icons.my_location,
              label: AppI18n.t('back_to_speaking_position'),
              color: fg,
              onPressed: onBackToSpeakingPosition,
            ),
            // 对应原项目 vBarDivider
            Container(width: 1, height: 20, color: fg.withValues(alpha: 0.3)),
            _BarButton(
              icon: Icons.play_arrow,
              label: AppI18n.t('read_aloud_from_here'),
              color: fg,
              onPressed: onReadFromHere,
            ),
          ],
        ),
      ),
    );
  }
}

class _BarButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onPressed;

  const _BarButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(color: color, fontSize: 13),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
