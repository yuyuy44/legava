import 'package:flutter/material.dart';
import 'package:legado_flutter/helpers/config/read_book_config.dart'; // ReadBookConfig

/// 边距配置对话框 - 对应原 Android 项目的 PaddingConfigDialog.kt
class PaddingConfigDialog extends StatefulWidget {
  const PaddingConfigDialog({super.key});

  @override
  State<PaddingConfigDialog> createState() => _PaddingConfigDialogState();
}

class _PaddingConfigDialogState extends State<PaddingConfigDialog> {
  late double _paddingTop;
  late double _paddingBottom;
  late double _paddingLeft;
  late double _paddingRight;

  @override
  void initState() {
    super.initState();
    final config = ReadBookConfig.instance;
    _paddingTop = config.paddingTop;
    _paddingBottom = config.paddingBottom;
    _paddingLeft = config.paddingLeft;
    _paddingRight = config.paddingRight;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('边距配置'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildSlider('上边距', _paddingTop, (value) {
              setState(() => _paddingTop = value);
              ReadBookConfig.instance.paddingTop = value;
            }),
            _buildSlider('下边距', _paddingBottom, (value) {
              setState(() => _paddingBottom = value);
              ReadBookConfig.instance.paddingBottom = value;
            }),
            _buildSlider('左边距', _paddingLeft, (value) {
              setState(() => _paddingLeft = value);
              ReadBookConfig.instance.paddingLeft = value;
            }),
            _buildSlider('右边距', _paddingRight, (value) {
              setState(() => _paddingRight = value);
              ReadBookConfig.instance.paddingRight = value;
            }),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        ElevatedButton(
          onPressed: () {
            // 提前捕获 Navigator（对应原项目 Line 39）
            final navigator = Navigator.of(context);
            ReadBookConfig.instance.save().then((_) {
              if (!mounted) return;
              navigator.pop();
            });
          },
          child: const Text('确定'),
        ),
      ],
    );
  }

  Widget _buildSlider(
    String label,
    double value,
    ValueChanged<double> onChanged,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label),
        Slider(
          value: value,
          min: 0,
          max: 100,
          divisions: 100,
          label: value.toInt().toString(),
          onChanged: onChanged,
        ),
      ],
    );
  }
}
