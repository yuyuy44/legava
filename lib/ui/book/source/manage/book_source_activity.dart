import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'book_source_view_model.dart';

/// 书源管理界面 - 对应原 Android 项目的 BookSourceActivity.kt
///
/// TODO: 需要实现完整的书源管理功能
/// 包括：书源列表、排序、筛选、导入、导出、调试等
class BookSourceManageScreen extends ConsumerWidget {
  const BookSourceManageScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.watch(bookSourceManageProvider.notifier);
    final state = ref.watch(bookSourceManageProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('书源管理'),
        actions: [
          // 搜索按钮
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () {
              // TODO: 显示搜索对话框
            },
          ),
          // 更多操作菜单
          PopupMenuButton<String>(
            onSelected: (value) {
              _handleMenuAction(context, value, notifier);
            },
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'import', child: Text('导入书源')),
              const PopupMenuItem(value: 'export', child: Text('导出书源')),
              const PopupMenuItem(value: 'sort', child: Text('排序')),
              const PopupMenuItem(value: 'group', child: Text('分组管理')),
              const PopupMenuItem(value: 'check', child: Text('校验书源')),
            ],
          ),
        ],
      ),
      body: _buildBody(context, state, notifier),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          // TODO: 添加新书源
        },
        child: const Icon(Icons.add),
      ),
    );
  }

  /// 构建主体内容
  Widget _buildBody(
    BuildContext context,
    BookSourceManageState state,
    BookSourceManageNotifier notifier,
  ) {
    if (state.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (state.sources.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.library_books, size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            Text('暂无书源', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () {
                // TODO: 导入书源
              },
              icon: const Icon(Icons.download),
              label: const Text('导入书源'),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      itemCount: state.sources.length,
      itemBuilder: (context, index) {
        final source = state.sources[index];
        return ListTile(
          leading: CircleAvatar(child: Text(source.bookSourceName[0])),
          title: Text(source.bookSourceName),
          subtitle: Text(source.bookSourceUrl),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 启用状态开关
              Switch(
                value: source.enabled,
                onChanged: (value) {
                  // TODO: 实现启用/禁用功能
                  // notifier.enableSources(value, [source]);
                },
              ),
              // 更多操作
              IconButton(
                icon: const Icon(Icons.more_vert),
                onPressed: () {
                  _showSourceActions(context, source, notifier);
                },
              ),
            ],
          ),
          onTap: () {
            // TODO: 编辑书源
          },
        );
      },
    );
  }

  /// 处理菜单操作
  void _handleMenuAction(
    BuildContext context,
    String action,
    BookSourceManageNotifier notifier,
  ) {
    switch (action) {
      case 'import':
        // TODO: 导入书源
        break;
      case 'export':
        // TODO: 导出书源
        break;
      case 'sort':
        // TODO: 显示排序对话框
        break;
      case 'group':
        // TODO: 显示分组管理对话框
        break;
      case 'check':
        // TODO: 校验书源
        break;
    }
  }

  /// 显示书源操作菜单
  void _showSourceActions(
    BuildContext context,
    dynamic source,
    BookSourceManageNotifier notifier,
  ) {
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('编辑'),
              onTap: () {
                Navigator.pop(context);
                // TODO: 编辑书源
              },
            ),
            ListTile(
              leading: const Icon(Icons.bug_report),
              title: const Text('调试'),
              onTap: () {
                Navigator.pop(context);
                // TODO: 调试书源
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete),
              title: const Text('删除'),
              onTap: () {
                Navigator.pop(context);
                // TODO: 删除书源
              },
            ),
          ],
        ),
      ),
    );
  }
}
