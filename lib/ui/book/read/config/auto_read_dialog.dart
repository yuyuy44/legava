import 'package:flutter/material.dart';
import 'package:legado_flutter/helpers/config/read_book_config.dart'; // ReadBookConfig

/// 自动阅读对话框 - 对应原 Android 项目的 AutoReadDialog.kt
class AutoReadDialog extends StatefulWidget {
  const AutoReadDialog({super.key});

  @override
  State<AutoReadDialog> createState() => _AutoReadDialogState();
}

class _AutoReadDialogState extends State<AutoReadDialog> {
  late int _autoReadSpeed;

  @override
  void initState() {
    super.initState();
    _autoReadSpeed = ReadBookConfig.instance.autoReadSpeed;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('自动阅读'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 自动阅读速度控制（秒/页）
          Slider(
            value: _autoReadSpeed.toDouble(),
            min: 1.0,
            max: 60.0,
            divisions: 59,
            label: '$_autoReadSpeed秒',
            onChanged: (value) {
              setState(() => _autoReadSpeed = value.toInt());
              ReadBookConfig.instance.autoReadSpeed = _autoReadSpeed;
            },
          ),
          Text('翻页间隔: $_autoReadSpeed秒/页'),
          const SizedBox(height: 8),
          const Text(
            '提示：启动自动阅读后，将按设定间隔自动翻页',
            style: TextStyle(fontSize: 12, color: Colors.grey),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('关闭'),
        ),
        ElevatedButton(
          onPressed: () {
            // 保存配置并关闭（对应原项目 Line 91-93）
            ReadBookConfig.instance.autoReadSpeed = _autoReadSpeed;
            final navigator = Navigator.of(context);
            ReadBookConfig.instance.save().then((_) {
              if (!mounted) return;
              navigator.pop(_autoReadSpeed);
            });
          },
          child: const Text('确定'),
        ),
      ],
    );
  }
}
