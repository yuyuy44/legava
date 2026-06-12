import 'package:flutter/material.dart';
import 'package:legado_flutter/helpers/config/app_config.dart'; // AppConfig

/// 电子墨水阈值调节对话框 - 对应原项目 MangaEpaperDialog.kt
///
/// 实现功能：
/// - 阈值滑块调节（0-255，默认128）
/// - 实时预览更新
/// - 确定/取消按钮
class MangaEpaperDialog extends StatefulWidget {
  /// 阈值变更回调（对应原项目 Callback.updateEepaper）
  final ValueChanged<int>? onThresholdChanged;

  const MangaEpaperDialog({super.key, this.onThresholdChanged});

  @override
  State<MangaEpaperDialog> createState() => _MangaEpaperDialogState();
}

class _MangaEpaperDialogState extends State<MangaEpaperDialog> {
  late int _threshold;

  @override
  void initState() {
    super.initState();
    // 从 AppConfig 加载当前阈值（对应原项目 Line 31）
    _threshold = AppConfig.instance.mangaEInkThreshold;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('墨水屏设置'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 阈值滑块（对应原项目 dsbEpaper Line 31-38）
          Text('阈值: $_threshold'),
          Slider(
            value: _threshold.toDouble(),
            min: 0,
            max: 255,
            divisions: 255,
            label: '$_threshold',
            onChanged: (value) {
              setState(() {
                _threshold = value.toInt();
              });
              // 实时通知阅读器更新（对应原项目 dsbEpaper.onChanged Line 35-38）
              widget.onThresholdChanged?.call(_threshold);
            },
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        TextButton(
          onPressed: () {
            // 保存阈值到 AppConfig（对应原项目 onDismiss Line 41-44）
            AppConfig.instance.mangaEInkThreshold = _threshold;
            Navigator.pop(context);
          },
          child: const Text('确定'),
        ),
      ],
    );
  }
}
