/// 视频播放设置弹窗 - 对应原项目 ui/video/config/SettingsDialog.kt
/// （布局 res/layout/dialog_video_settings.xml）
///
/// 上游 5 项：
/// 1. 自动播放 `autoPlay`（关掉时隐藏「直接全屏播放」，与上游
///    `ctStartFull.visibility = if (isChecked) VISIBLE else GONE` 一致）
/// 2. 默认悬浮窗播放 `defaultFloatWindow`
/// 3. 直接全屏播放 `startFull`
/// 4. 全屏时显示底部进度条 `fullBottomProgressBar`
/// 5. 长按倍速 `longPressSpeed`（5..60，单位 0.1x，默认 30，带「默认」按钮）
library;

import 'package:legava/generated/i18n_keys.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';

import '../../helpers/config/video_play_config.dart';

/// 显示视频播放设置
Future<void> showVideoSettingsDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const VideoSettingsDialog(),
  );
}

class VideoSettingsDialog extends StatefulWidget {
  const VideoSettingsDialog({super.key});

  @override
  State<VideoSettingsDialog> createState() => _VideoSettingsDialogState();
}

class _VideoSettingsDialogState extends State<VideoSettingsDialog> {
  final VideoPlayConfig _config = VideoPlayConfig.instance;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // 与上游 dialog_video_settings.xml 一致：标题 18sp、强调色
    final titleColor = theme.colorScheme.primary;

    return AlertDialog(
      titlePadding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      contentPadding: const EdgeInsets.fromLTRB(0, 8, 0, 0),
      title: Text(
        'config_settings'.getString(context),
        style: TextStyle(fontSize: 18, color: titleColor),
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SwitchListTile(
                title: Text('auto_play'.getString(context)),
                value: _config.autoPlay,
                onChanged: (value) {
                  setState(() => _config.autoPlay = value);
                },
              ),
              SwitchListTile(
                title: Text('default_float_window'.getString(context)),
                value: _config.defaultFloatWindow,
                onChanged: (value) {
                  setState(() => _config.defaultFloatWindow = value);
                },
              ),
              // 对应上游 ctStartFull：自动播放关闭时保留占位高度，
              // 避免切换开关时弹窗尺寸跳动。
              Visibility(
                visible: _config.autoPlay,
                maintainSize: true,
                maintainAnimation: true,
                maintainState: true,
                child: SwitchListTile(
                  title: Text('start_full'.getString(context)),
                  value: _config.startFull,
                  onChanged: (value) {
                    setState(() => _config.startFull = value);
                  },
                ),
              ),
              SwitchListTile(
                title: Text('full_bottom_progress'.getString(context)),
                value: _config.fullBottomProgressBar,
                onChanged: (value) {
                  setState(() => _config.fullBottomProgressBar = value);
                },
              ),
              // 以下两项为本端扩展：上游不可配，用户要求手势可自定义
              SwitchListTile(
                title: Text('video_gestures'.getString(context)),
                subtitle: Text('video_gestures_summary'.getString(context)),
                value: _config.gesturesEnabled,
                onChanged: (value) {
                  setState(() => _config.gesturesEnabled = value);
                },
              ),
              ListTile(
                title: Text('video_seek_step'.getString(context)),
                subtitle: Text(
                  I18nFmt.videoSeekStepSummary(
                    (_config.seekStepMs / 1000).toStringAsFixed(1),
                  ),
                ),
                onTap: _pickSeekStep,
              ),
              ListTile(
                title: Text('press_speed'.getString(context)),
                subtitle: Text(
                  I18nFmt.pressSpeedSummary(
                    _config.longPressSpeedValue.toStringAsFixed(1),
                  ),
                ),
                onTap: _pickLongPressSpeed,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('ok'.getString(context)),
        ),
      ],
    );
  }

  /// 长按倍速选择（对应上游 NumberPickerDialog，5..60，默认按钮重置为 30）
  Future<void> _pickLongPressSpeed() async {
    var value = _config.longPressSpeed;
    final picked = await showDialog<int>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text('press_speed'.getString(dialogContext)),
          content: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.remove),
                onPressed: value > VideoPlayConfig.minLongPressSpeed
                    ? () => setDialogState(() => value--)
                    : null,
              ),
              Container(
                width: 96,
                alignment: Alignment.center,
                child: Text(
                  (value / 10.0).toStringAsFixed(1),
                  style: const TextStyle(fontSize: 24),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.add),
                onPressed: value < VideoPlayConfig.maxLongPressSpeed
                    ? () => setDialogState(() => value++)
                    : null,
              ),
            ],
          ),
          actions: [
            // 对应上游 setCustomButton(btn_default_s) { VideoPlay.longPressSpeed = 30 }
            TextButton(
              onPressed: () => setDialogState(
                () => value = VideoPlayConfig.defaultLongPressSpeed,
              ),
              child: Text('btn_default_s'.getString(dialogContext)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text('cancel'.getString(dialogContext)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, value),
              child: Text('ok'.getString(dialogContext)),
            ),
          ],
        ),
      ),
    );
    if (picked != null) {
      setState(() => _config.longPressSpeed = picked);
    }
  }

  /// 快进/快退步长（本端扩展，100..5000ms，步进 100ms）
  Future<void> _pickSeekStep() async {
    var value = _config.seekStepMs;
    final picked = await showDialog<int>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text('video_seek_step'.getString(dialogContext)),
          content: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.remove),
                onPressed: value > VideoPlayConfig.minSeekStepMs
                    ? () => setDialogState(() => value -= 100)
                    : null,
              ),
              Container(
                width: 100,
                alignment: Alignment.center,
                child: Text(
                  '${(value / 1000).toStringAsFixed(1)}s',
                  style: const TextStyle(fontSize: 24),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.add),
                onPressed: value < VideoPlayConfig.maxSeekStepMs
                    ? () => setDialogState(() => value += 100)
                    : null,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => setDialogState(
                () => value = VideoPlayConfig.defaultSeekStepMs,
              ),
              child: Text('btn_default_s'.getString(dialogContext)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text('cancel'.getString(dialogContext)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, value),
              child: Text('ok'.getString(dialogContext)),
            ),
          ],
        ),
      ),
    );
    if (picked != null) setState(() => _config.seekStepMs = picked);
  }
}
