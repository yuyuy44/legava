import 'package:flutter/material.dart';
import 'package:legado_flutter/helpers/config/app_config.dart'; // AppConfig

/// 翻页按键配置对话框 - 对应原 Android 项目的 PageKeyDialog.kt
class PageKeyDialog extends StatefulWidget {
  const PageKeyDialog({super.key});

  @override
  State<PageKeyDialog> createState() => _PageKeyDialogState();
}

class _PageKeyDialogState extends State<PageKeyDialog> {
  late bool _volumeKeyPage;
  late bool _volumeKeyPageOnPlay;
  late bool _keyPageOnLongPress;
  late bool _mouseWheelPage;
  late bool _backKeyExit;

  @override
  void initState() {
    super.initState();
    final config = AppConfig.instance;
    _volumeKeyPage = config.volumeKeyPage;
    _volumeKeyPageOnPlay = config.volumeKeyPageOnPlay;
    _keyPageOnLongPress = config.keyPageOnLongPress;
    _mouseWheelPage = config.mouseWheelPage;
    _backKeyExit = config.backKeyExit;
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final bgColor =
        isLight ? const Color(0xFFEEEEEE) : const Color(0xFF2C2C2C);
    final textColor = isLight ? Colors.black87 : Colors.white70;

    return Align(
      alignment: Alignment.bottomCenter,
      child: Material(
        color: bgColor,
        borderRadius:
            const BorderRadius.vertical(top: Radius.circular(12)),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 顶部标题栏
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
                child: Row(
                  children: [
                    Text(
                      '翻页按键配置',
                      style: TextStyle(
                        color: textColor,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: Icon(Icons.close, color: textColor, size: 20),
                      onPressed: () => Navigator.pop(context),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SwitchListTile(
                        title: const Text('音量键翻页'),
                        subtitle: const Text('使用音量上下键进行翻页'),
                        value: _volumeKeyPage,
                        onChanged: (value) {
                          setState(() => _volumeKeyPage = value);
                          AppConfig.instance.volumeKeyPage = value;
                        },
                      ),
                      SwitchListTile(
                        title: const Text('朗读时音量键翻页'),
                        subtitle: const Text('朗读播放时仍允许音量键翻页'),
                        value: _volumeKeyPageOnPlay,
                        onChanged: (value) {
                          setState(() => _volumeKeyPageOnPlay = value);
                          AppConfig.instance.volumeKeyPageOnPlay = value;
                        },
                      ),
                      SwitchListTile(
                        title: const Text('长按按键翻页'),
                        subtitle: const Text('长按按键时才翻页，否则仅首次按下翻页'),
                        value: _keyPageOnLongPress,
                        onChanged: (value) {
                          setState(() => _keyPageOnLongPress = value);
                          AppConfig.instance.keyPageOnLongPress = value;
                        },
                      ),
                      SwitchListTile(
                        title: const Text('鼠标滚轮翻页'),
                        subtitle: const Text('使用鼠标滚轮进行翻页'),
                        value: _mouseWheelPage,
                        onChanged: (value) {
                          setState(() => _mouseWheelPage = value);
                          AppConfig.instance.mouseWheelPage = value;
                        },
                      ),
                      SwitchListTile(
                        title: const Text('返回键退出'),
                        subtitle: const Text('按返回键退出阅读器'),
                        value: _backKeyExit,
                        onChanged: (value) {
                          setState(() => _backKeyExit = value);
                          AppConfig.instance.backKeyExit = value;
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
