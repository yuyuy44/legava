/// 发现页面 - 对应原 Android 项目的 ExploreFragment
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'explore_view_model.dart';

/// 发现页面
class ExplorePage extends ConsumerWidget {
  const ExplorePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(exploreViewModelProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('发现'),
        actions: [
          // TODO: 添加书源管理按钮
          IconButton(
            icon: const Icon(Icons.manage_search),
            onPressed: () {
              // TODO: 打开书源管理页面
            },
          ),
        ],
      ),
      body: state.isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
              itemCount: 0, // TODO: 替换为实际的书源数量
              itemBuilder: (context, index) {
                // TODO: 实现书源列表项
                // 对应原项目 ExploreAdapter
                return ListTile(
                  leading: const Icon(Icons.explore),
                  title: const Text('书源名称'),
                  subtitle: const Text('书源描述'),
                  trailing: PopupMenuButton<String>(
                    onSelected: (value) => _handleMenuSelect(value),
                    itemBuilder: (context) => [
                      const PopupMenuItem(value: 'top', child: Text('置顶')),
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
        // TODO: 置顶书源
        break;
      case 'delete':
        // TODO: 删除书源
        break;
    }
  }
}
