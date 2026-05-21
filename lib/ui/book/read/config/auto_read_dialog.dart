import 'package:flutter/material.dart';
import 'package:legado_flutter/helpers/config/read_book_config.dart'; // ReadBookConfig

/// 自动阅读对话框回调（对应原项目 AutoReadDialog.CallBack）
class AutoReadDialogCallBack {
  final VoidCallback? showMenuBar;
  final VoidCallback? openChapterList;
  final VoidCallback? autoPageStop;

  const AutoReadDialogCallBack({
    this.showMenuBar,
    this.openChapterList,
    this.autoPageStop,
  });
}

/// 自动阅读对话框 - 对应原 Android 项目的 AutoReadDialog.kt
class AutoReadDialog extends StatefulWidget {
  final AutoReadDialogCallBack? callBack;

  const AutoReadDialog({super.key, this.callBack});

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
        if (widget.callBack?.openChapterList != null)
          TextButton(
            onPressed: widget.callBack!.openChapterList,
            child: const Text('目录'),
          ),
        if (widget.callBack?.showMenuBar != null)
          TextButton(
            onPressed: () {
              widget.callBack!.showMenuBar!();
              Navigator.pop(context);
            },
            child: const Text('菜单'),
          ),
        if (widget.callBack?.autoPageStop != null)
          TextButton(
            onPressed: () {
              widget.callBack!.autoPageStop!();
              Navigator.pop(context);
            },
            child: const Text('停止'),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('关闭'),
        ),
        ElevatedButton(
          onPressed: () {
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
