/// 主题列表对话框 - 对应原 Android 项目的 ThemeListDialog.kt
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 主题配置数据模型
class ThemeConfig {
  final String themeName;
  final Map<String, dynamic> config;

  ThemeConfig({required this.themeName, required this.config});

  factory ThemeConfig.fromJson(Map<String, dynamic> json) {
    return ThemeConfig(
      themeName: json['themeName'] as String,
      config: json['config'] as Map<String, dynamic>,
    );
  }

  Map<String, dynamic> toJson() {
    return {'themeName': themeName, 'config': config};
  }
}

/// 主题列表对话框
class ThemeListDialog extends ConsumerStatefulWidget {
  const ThemeListDialog({super.key});

  @override
  ConsumerState<ThemeListDialog> createState() => _ThemeListDialogState();
}

class _ThemeListDialogState extends ConsumerState<ThemeListDialog> {
  List<ThemeConfig> _themeList = [];

  @override
  void initState() {
    super.initState();
    _loadThemes();
  }

  /// 加载主题列表
  Future<void> _loadThemes() async {
    // TODO: 实现 ThemeConfig.configList
    // 从本地存储或数据库加载主题配置列表
    print('TODO: 加载主题列表');

    setState(() {
      _themeList = [
        // 示例数据
        ThemeConfig(themeName: '默认主题', config: {}),
        ThemeConfig(themeName: '深色主题', config: {}),
      ];
    });
  }

  /// 导入主题
  Future<void> _importTheme() async {
    // TODO: 实现从剪贴板导入主题
    // 1. 获取剪贴板文本
    // 2. 解析 JSON
    // 3. 调用 ThemeConfig.addConfig()
    // 4. 刷新列表
    print('TODO: 导入主题配置');

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('请粘贴主题配置 JSON')));
  }

  /// 删除主题
  void _deleteTheme(int index) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除主题'),
        content: const Text('确定要删除这个主题吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              // TODO: 实现 ThemeConfig.delConfig(index)
              print('TODO: 删除主题索引: $index');

              setState(() {
                _themeList.removeAt(index);
              });

              Navigator.pop(context);
            },
            child: const Text('删除'),
          ),
        ],
      ),
    );
  }

  /// 分享主题
  void _shareTheme(int index) {
    // TODO: 实现主题分享
    // 1. 将主题配置转换为 JSON
    // 2. 调用系统分享功能
    final theme = _themeList[index];
    final json = theme.toJson();
    print('TODO: 分享主题: $json');

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('主题已复制到剪贴板')));
  }

  /// 应用主题
  void _applyTheme(int index) {
    // TODO: 实现 ThemeConfig.applyConfig()
    // 应用选中的主题配置
    final theme = _themeList[index];
    print('TODO: 应用主题: ${theme.themeName}');

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('已应用主题: ${theme.themeName}')));

    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 标题栏
          Container(
            padding: const EdgeInsets.all(16),
            color: Theme.of(context).primaryColor,
            child: Row(
              children: [
                const Text(
                  '主题列表',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.add, color: Colors.white),
                  tooltip: '导入主题',
                  onPressed: _importTheme,
                ),
              ],
            ),
          ),

          // 主题列表
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: _themeList.length,
              itemBuilder: (context, index) {
                final theme = _themeList[index];
                return ListTile(
                  title: Text(theme.themeName),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.share),
                        tooltip: '分享',
                        onPressed: () => _shareTheme(index),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete),
                        tooltip: '删除',
                        onPressed: () => _deleteTheme(index),
                      ),
                    ],
                  ),
                  onTap: () => _applyTheme(index),
                );
              },
            ),
          ),

          // 底部按钮
          Padding(
            padding: const EdgeInsets.all(8),
            child: TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('关闭'),
            ),
          ),
        ],
      ),
    );
  }
}
