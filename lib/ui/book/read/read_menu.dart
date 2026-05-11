import 'package:flutter/material.dart';

/// 阅读菜单 - 对应原 Android 项目的 ReadMenu.kt
///
/// TODO: 需要实现完整的阅读菜单功能
/// 包括：设置按钮、亮度调节、字体调节、背景选择等
class ReadMenu extends StatelessWidget {
  final VoidCallback? onClose;
  final VoidCallback? onSettings;
  final VoidCallback? onBrightness;
  final VoidCallback? onFontSize;
  final VoidCallback? onBackground;

  const ReadMenu({
    super.key,
    this.onClose,
    this.onSettings,
    this.onBrightness,
    this.onFontSize,
    this.onBackground,
  });

  @override
  Widget build(BuildContext context) {
    // TODO: 实现完整的阅读菜单 UI
    return Container(
      color: Colors.black54,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // 顶部工具栏
          _buildTopBar(context),

          // 底部控制栏
          _buildBottomBar(context),
        ],
      ),
    );
  }

  Widget _buildTopBar(BuildContext context) {
    return AppBar(
      title: const Text('阅读菜单'),
      actions: [IconButton(icon: const Icon(Icons.close), onPressed: onClose)],
    );
  }

  Widget _buildBottomBar(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: onSettings,
            tooltip: '设置',
          ),
          IconButton(
            icon: const Icon(Icons.brightness_6),
            onPressed: onBrightness,
            tooltip: '亮度',
          ),
          IconButton(
            icon: const Icon(Icons.text_fields),
            onPressed: onFontSize,
            tooltip: '字体',
          ),
          IconButton(
            icon: const Icon(Icons.palette),
            onPressed: onBackground,
            tooltip: '背景',
          ),
        ],
      ),
    );
  }
}
