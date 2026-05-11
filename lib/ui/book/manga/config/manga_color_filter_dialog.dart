import 'package:flutter/material.dart';
import 'package:legado_flutter/helpers/config/app_config.dart'; // AppConfig
import 'manga_color_filter_config.dart';

/// 漫画颜色滤镜对话框 - 对应原项目 MangaColorFilterDialog.kt
///
/// 实现功能：
/// - 亮度调节（0-255）
/// - R/G/B/A 通道调节（0-255）
/// - 实时预览更新
class MangaColorFilterDialog extends StatefulWidget {
  final MangaColorFilterConfig initialConfig;
  final Function(MangaColorFilterConfig)? onConfigChanged;

  MangaColorFilterDialog({
    super.key,
    MangaColorFilterConfig? initialConfig,
    this.onConfigChanged,
  }) : initialConfig = initialConfig ?? MangaColorFilterConfig();

  @override
  State<MangaColorFilterDialog> createState() => _MangaColorFilterDialogState();
}

class _MangaColorFilterDialogState extends State<MangaColorFilterDialog> {
  late MangaColorFilterConfig config;

  @override
  void initState() {
    super.initState();
    config = MangaColorFilterConfig(
      r: widget.initialConfig.r,
      g: widget.initialConfig.g,
      b: widget.initialConfig.b,
      a: widget.initialConfig.a,
      l: widget.initialConfig.l,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('颜色滤镜'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 亮度滑块（对应原项目 dsbBrightness Line 37-38, 47-50）
            _buildSlider(
              label: '亮度',
              value: config.l.toDouble(),
              onChanged: (value) {
                setState(() {
                  config.l = value.toInt();
                });
                widget.onConfigChanged?.call(config);
              },
            ),
            // R 通道滑块（对应原项目 dsbR Line 38, 51-54）
            _buildSlider(
              label: '红色 (R)',
              value: config.r.toDouble(),
              onChanged: (value) {
                setState(() {
                  config.r = value.toInt();
                });
                widget.onConfigChanged?.call(config);
              },
            ),
            // G 通道滑块（对应原项目 dsbG Line 39, 55-58）
            _buildSlider(
              label: '绿色 (G)',
              value: config.g.toDouble(),
              onChanged: (value) {
                setState(() {
                  config.g = value.toInt();
                });
                widget.onConfigChanged?.call(config);
              },
            ),
            // B 通道滑块（对应原项目 dsbB Line 40, 59-62）
            _buildSlider(
              label: '蓝色 (B)',
              value: config.b.toDouble(),
              onChanged: (value) {
                setState(() {
                  config.b = value.toInt();
                });
                widget.onConfigChanged?.call(config);
              },
            ),
            // A 通道滑块（对应原项目 dsbA Line 41, 63-66）
            _buildSlider(
              label: '透明度 (A)',
              value: config.a.toDouble(),
              onChanged: (value) {
                setState(() {
                  config.a = value.toInt();
                });
                widget.onConfigChanged?.call(config);
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        TextButton(
          onPressed: () {
            // 保存配置到 AppConfig（对应原项目 Line 72）
            AppConfig.instance.mangaColorFilter = config.toJson();
            Navigator.pop(context);
          },
          child: const Text('确定'),
        ),
      ],
    );
  }

  /// 构建滑块组件
  Widget _buildSlider({
    required String label,
    required double value,
    required ValueChanged<double> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label),
        Slider(
          value: value,
          min: 0,
          max: 255,
          divisions: 255,
          label: value.toInt().toString(),
          onChanged: onChanged,
        ),
      ],
    );
  }
}
