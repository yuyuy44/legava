import 'package:flutter/material.dart';
import 'package:legado_flutter/helpers/config/read_book_config.dart'; // ReadBookConfig

/// 阅读样式对话框 - 对应原 Android 项目的 ReadStyleDialog.kt
class ReadStyleDialog extends StatefulWidget {
  const ReadStyleDialog({super.key});

  @override
  State<ReadStyleDialog> createState() => _ReadStyleDialogState();
}

class _ReadStyleDialogState extends State<ReadStyleDialog> {
  late double _fontSize;
  late double _lineSpacing;
  late double _paragraphSpacing;

  @override
  void initState() {
    super.initState();
    final config = ReadBookConfig.instance;
    _fontSize = config.textSize.toDouble();
    _lineSpacing = config.lineSpacing;
    _paragraphSpacing = config.paragraphSpacing;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('阅读样式'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 字体大小（对应原项目 Line 106-108）
            _buildSlider('字体大小', _fontSize, 12.0, 30.0, 18, (value) {
              setState(() => _fontSize = value);
              ReadBookConfig.instance.textSize = value.toInt();
            }),
            const SizedBox(height: 16),
            // 行距（对应原项目 Line 94-95）
            _buildSlider('行距', _lineSpacing, 1.0, 3.0, 20, (value) {
              setState(() => _lineSpacing = value);
              ReadBookConfig.instance.lineSpacing = value;
            }),
            const SizedBox(height: 16),
            // 段落间距（对应原项目 Line 98-100）
            _buildSlider('段落间距', _paragraphSpacing, 0.0, 50.0, 50, (value) {
              setState(() => _paragraphSpacing = value);
              ReadBookConfig.instance.paragraphSpacing = value;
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
            // 保存配置（对应原项目 ReadBookConfig.save）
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
    double min,
    double max,
    int divisions,
    ValueChanged<double> onChanged,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label),
        Slider(
          value: value,
          min: min,
          max: max,
          divisions: divisions,
          label: value.toStringAsFixed(1),
          onChanged: onChanged,
        ),
      ],
    );
  }
}
