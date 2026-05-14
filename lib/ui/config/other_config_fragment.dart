/// 其他设置页面 - 对应原 Android 项目的 OtherConfigFragment.kt
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/helpers/config/app_config.dart';
import 'package:legado_flutter/ui/config/config_view_model.dart';
import 'check_source_config_dialog.dart';

/// 其他设置 Fragment
class OtherConfigFragment extends ConsumerStatefulWidget {
  const OtherConfigFragment({super.key});

  @override
  ConsumerState<OtherConfigFragment> createState() =>
      _OtherConfigFragmentState();
}

class _OtherConfigFragmentState extends ConsumerState<OtherConfigFragment> {
  @override
  Widget build(BuildContext context) {
    final viewModel = ref.read(configViewModelProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('其他设置')),
      body: ListView(
        children: [
          // ==================== 主界面设置（对应原项目 XML Line 12-54）====================
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Text(
              '主界面',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),

          // 自动刷新（对应原项目 XML Line 19-24）
          SwitchListTile(
            title: const Text('自动刷新'),
            subtitle: const Text('启动时自动刷新书架'),
            value: AppConfig.instance.autoRefresh,
            onChanged: (value) {
              setState(() {
                AppConfig.instance.autoRefresh = value;
              });
            },
          ),

          // 默认打开上次阅读（对应原项目 XML Line 26-31）
          SwitchListTile(
            title: const Text('默认打开上次阅读'),
            subtitle: const Text('启动时自动打开上次阅读的书籍'),
            value: AppConfig.instance.defaultToRead,
            onChanged: (value) {
              setState(() {
                AppConfig.instance.defaultToRead = value;
              });
            },
          ),

          // 显示发现页（对应原项目 XML Line 33-37）
          SwitchListTile(
            title: const Text('显示发现页'),
            value: AppConfig.instance.showDiscovery,
            onChanged: (value) {
              setState(() {
                AppConfig.instance.showDiscovery = value;
              });
            },
          ),

          // 显示订阅源（对应原项目 XML Line 39-43）
          SwitchListTile(
            title: const Text('显示订阅源'),
            value: AppConfig.instance.showRss,
            onChanged: (value) {
              setState(() {
                AppConfig.instance.showRss = value;
              });
            },
          ),

          const Divider(),

          // ==================== 其他设置（对应原项目 XML Line 56-226）====================
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Text(
              '其他设置',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),

          // 书源校验配置（对应原项目 XML Line 86-88）
          ListTile(
            title: const Text('书源校验配置'),
            trailing: const Icon(Icons.settings),
            onTap: () {
              showDialog(
                context: context,
                builder: (context) => const CheckSourceConfigDialog(),
              );
            },
          ),

          // 清除缓存（对应原项目 XML Line 183-186）
          ListTile(
            title: const Text('清除缓存'),
            subtitle: const Text('清除应用缓存数据'),
            trailing: const Icon(Icons.cleaning_services),
            onTap: () => _showClearCacheDialog(viewModel),
          ),

          // 清除 WebView 数据（对应原项目 XML Line 188-192）
          ListTile(
            title: const Text('清除 WebView 数据'),
            subtitle: const Text('清除 WebView 缓存数据'),
            trailing: const Icon(Icons.web),
            onTap: () => _showClearWebViewDataDialog(viewModel),
          ),

          // 压缩数据库（对应原项目 XML Line 194-198）
          ListTile(
            title: const Text('压缩数据库'),
            subtitle: const Text('优化数据库存储空间'),
            trailing: const Icon(Icons.storage),
            onTap: () => _showShrinkDatabaseDialog(viewModel),
          ),
        ],
      ),
    );
  }

  /// 显示清除缓存对话框（对应原项目 Line 273-283）
  void _showClearCacheDialog(ConfigViewModel viewModel) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('清除缓存'),
        content: const Text('确定要清除缓存吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              viewModel.clearCache();
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  /// 显示清除 WebView 数据对话框（对应原项目 Line 294-301）
  void _showClearWebViewDataDialog(ConfigViewModel viewModel) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('清除 WebView 数据'),
        content: const Text('确定要清除 WebView 数据吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              viewModel.clearWebViewData();
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  /// 显示压缩数据库对话框（对应原项目 Line 285-292）
  void _showShrinkDatabaseDialog(ConfigViewModel viewModel) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('压缩数据库'),
        content: const Text('确定要压缩数据库吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              viewModel.shrinkDatabase();
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }
}
