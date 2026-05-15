/// 发现页面 - 对应原 Android 项目的 ExploreFragment
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'explore_view_model.dart';
import 'package:legado_flutter/ui/book/source/manage/book_source_activity.dart'; // BookSourceManageScreen
import 'package:legado_flutter/data/entities/book_source_part.dart'; // BookSourcePart

/// 发现页面
class ExplorePage extends ConsumerStatefulWidget {
  const ExplorePage({super.key});

  @override
  ConsumerState<ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends ConsumerState<ExplorePage> {
  @override
  Widget build(BuildContext context) {
    final state = ref.watch(exploreViewModelProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('发现'),
        actions: [
          // 书源管理按钮（对应原项目 BookSourceActivity）
          IconButton(
            icon: const Icon(Icons.manage_search),
            onPressed: () {
              // 打开书源管理页面
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const BookSourceManageScreen(),
                ),
              );
            },
          ),
        ],
      ),
      body: state.isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
              itemCount: state.sources.length, // 使用实际的书源数量
              itemBuilder: (context, index) {
                final source = state.sources[index];
                return _buildSourceItem(source);
              },
            ),
    );
  }

  /// 构建书源列表项
  ///
  /// 对应原项目 ExploreAdapter
  Widget _buildSourceItem(BookSourcePart source) {
    return ListTile(
      leading: Icon(
        source.enabled ? Icons.explore : Icons.explore_off,
        color: source.enabled ? null : Colors.grey,
      ),
      title: Text(
        source.bookSourceName,
        style: TextStyle(color: source.enabled ? null : Colors.grey),
      ),
      subtitle: Text(
        source.bookSourceGroup?.isNotEmpty == true
            ? source.bookSourceGroup!
            : '未分组',
      ),
      trailing: PopupMenuButton<String>(
        onSelected: (value) => _handleMenuSelect(value, source),
        itemBuilder: (context) => [
          const PopupMenuItem(value: 'top', child: Text('置顶')),
          const PopupMenuItem(value: 'delete', child: Text('删除')),
        ],
      ),
    );
  }

  /// 处理菜单选择
  void _handleMenuSelect(String value, BookSourcePart source) {
    final viewModel = ref.read(exploreViewModelProvider.notifier);

    switch (value) {
      case 'top':
        // 置顶书源（对应原项目 ExploreViewModel.topSource）
        viewModel.topSource(source);
        break;
      case 'delete':
        // 删除书源（对应原项目 ExploreViewModel.deleteSource）
        _showDeleteConfirmDialog(source, viewModel);
        break;
    }
  }

  /// 显示删除确认对话框
  void _showDeleteConfirmDialog(
    BookSourcePart source,
    ExploreViewModel viewModel,
  ) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除书源'),
        content: Text('确定要删除书源 "${source.bookSourceName}" 吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              viewModel.deleteSource(source);
            },
            child: const Text('删除', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}
