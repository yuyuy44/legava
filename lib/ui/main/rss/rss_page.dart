/// RSS 订阅页面 - 对应原 Android 项目的 RssFragment
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'rss_view_model.dart';

/// RSS 订阅页面
class RssPage extends ConsumerWidget {
  const RssPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(rssViewModelProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('订阅'),
        actions: [
          // TODO: 添加 RSS 源管理按钮
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () {
              // TODO: 打开添加 RSS 源对话框
            },
          ),
        ],
      ),
      body: state.isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
              itemCount: 0, // TODO: 替换为实际的 RSS 源数量
              itemBuilder: (context, index) {
                // TODO: 实现 RSS 源列表项
                // 对应原项目 RssAdapter
                return ListTile(
                  leading: const Icon(Icons.rss_feed),
                  title: const Text('RSS 源名称'),
                  subtitle: const Text('RSS 源描述'),
                  trailing: PopupMenuButton<String>(
                    onSelected: (value) => _handleMenuSelect(value),
                    itemBuilder: (context) => [
                      const PopupMenuItem(value: 'top', child: Text('置顶')),
                      const PopupMenuItem(value: 'bottom', child: Text('置底')),
                      const PopupMenuItem(value: 'disable', child: Text('禁用')),
                      const PopupMenuItem(value: 'delete', child: Text('删除')),
                    ],
                  ),
                );
              },
            ),
    );
  }

  /// 处理菜单选择
  static void _handleMenuSelect(String value) {
    switch (value) {
      case 'top':
        // TODO: 置顶 RSS 源
        break;
      case 'bottom':
        // TODO: 置底 RSS 源
        break;
      case 'disable':
        // TODO: 禁用 RSS 源
        break;
      case 'delete':
        // TODO: 删除 RSS 源
        break;
    }
  }
}
