import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'book_source_edit_view_model.dart';

/// 书源编辑界面 - 对应原 Android 项目的 BookSourceEditActivity.kt
///
/// TODO: 需要实现完整的书源编辑功能（JSON 编辑器、规则测试等）
class BookSourceEditActivity extends ConsumerWidget {
  final String? bookSourceUrl; // null 表示新建

  const BookSourceEditActivity({super.key, this.bookSourceUrl});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.watch(bookSourceEditViewModelProvider.notifier);
    final state = ref.watch(bookSourceEditViewModelProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(bookSourceUrl == null ? '新书源' : '编辑书源'),
        actions: [
          IconButton(
            icon: const Icon(Icons.save),
            onPressed: () {
              _saveSource(context, notifier);
            },
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              _handleMenuAction(context, value, notifier);
            },
            itemBuilder: (context) => [
              const PopupMenuItem<String>(value: 'test', child: Text('测试书源')),
              const PopupMenuItem<String>(value: 'debug', child: Text('调试书源')),
              const PopupMenuItem<String>(
                value: 'format',
                child: Text('格式化 JSON'),
              ),
            ],
          ),
        ],
      ),
      body: _buildBody(context, state, notifier),
    );
  }

  /// 构建主体内容
  Widget _buildBody(
    BuildContext context,
    BookSourceEditState state,
    BookSourceEditViewModel notifier,
  ) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 基本信息
          _buildBasicInfoSection(context, state, notifier),
          const SizedBox(height: 16),
          // 搜索规则
          _buildSearchRuleSection(context, state, notifier),
          const SizedBox(height: 16),
          // 发现规则
          _buildExploreRuleSection(context, state, notifier),
          const SizedBox(height: 16),
          // 正文规则
          _buildContentRuleSection(context, state, notifier),
        ],
      ),
    );
  }

  /// 基本信息区域
  Widget _buildBasicInfoSection(
    BuildContext context,
    BookSourceEditState state,
    BookSourceEditViewModel notifier,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('基本信息', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            TextField(
              decoration: const InputDecoration(
                labelText: '书源名称',
                border: OutlineInputBorder(),
              ),
              onChanged: (value) {
                notifier.updateBookSourceName(value);
              },
            ),
            const SizedBox(height: 8),
            TextField(
              decoration: const InputDecoration(
                labelText: '书源 URL',
                border: OutlineInputBorder(),
              ),
              onChanged: (value) {
                notifier.updateBookSourceUrl(value);
              },
            ),
            const SizedBox(height: 8),
            TextField(
              decoration: const InputDecoration(
                labelText: '分组',
                border: OutlineInputBorder(),
              ),
              onChanged: (value) {
                notifier.updateBookSourceGroup(value);
              },
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Text('启用搜索'),
                Switch(
                  value: state.enabled,
                  onChanged: (value) {
                    notifier.toggleEnabled(value);
                  },
                ),
                const Spacer(),
                const Text('启用发现'),
                Switch(
                  value: state.enabledExplore,
                  onChanged: (value) {
                    notifier.toggleEnabledExplore(value);
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// 搜索规则区域
  Widget _buildSearchRuleSection(
    BuildContext context,
    BookSourceEditState state,
    BookSourceEditViewModel notifier,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('搜索规则', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            TextField(
              decoration: const InputDecoration(
                labelText: '搜索 URL',
                border: OutlineInputBorder(),
              ),
              maxLines: 3,
              onChanged: (value) {
                notifier.updateSearchUrl(value);
              },
            ),
            const SizedBox(height: 8),
            TextField(
              decoration: const InputDecoration(
                labelText: '书籍列表规则',
                border: OutlineInputBorder(),
              ),
              maxLines: 2,
              onChanged: (value) {
                notifier.updateRuleBookList(value);
              },
            ),
            const SizedBox(height: 8),
            TextField(
              decoration: const InputDecoration(
                labelText: '书名规则',
                border: OutlineInputBorder(),
              ),
              onChanged: (value) {
                notifier.updateRuleBookName(value);
              },
            ),
            const SizedBox(height: 8),
            TextField(
              decoration: const InputDecoration(
                labelText: '作者规则',
                border: OutlineInputBorder(),
              ),
              onChanged: (value) {
                notifier.updateRuleBookAuthor(value);
              },
            ),
          ],
        ),
      ),
    );
  }

  /// 发现规则区域
  Widget _buildExploreRuleSection(
    BuildContext context,
    BookSourceEditState state,
    BookSourceEditViewModel notifier,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('发现规则', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            TextField(
              decoration: const InputDecoration(
                labelText: '发现 URL',
                border: OutlineInputBorder(),
              ),
              maxLines: 3,
              onChanged: (value) {
                notifier.updateExploreUrl(value);
              },
            ),
          ],
        ),
      ),
    );
  }

  /// 正文规则区域
  Widget _buildContentRuleSection(
    BuildContext context,
    BookSourceEditState state,
    BookSourceEditViewModel notifier,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('正文规则', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            TextField(
              decoration: const InputDecoration(
                labelText: '目录 URL',
                border: OutlineInputBorder(),
              ),
              onChanged: (value) {
                notifier.updateTocUrl(value);
              },
            ),
            const SizedBox(height: 8),
            TextField(
              decoration: const InputDecoration(
                labelText: '章节列表规则',
                border: OutlineInputBorder(),
              ),
              maxLines: 2,
              onChanged: (value) {
                notifier.updateRuleTocList(value);
              },
            ),
            const SizedBox(height: 8),
            TextField(
              decoration: const InputDecoration(
                labelText: '正文内容规则',
                border: OutlineInputBorder(),
              ),
              maxLines: 3,
              onChanged: (value) {
                notifier.updateRuleBookContent(value);
              },
            ),
          ],
        ),
      ),
    );
  }

  /// 保存书源
  void _saveSource(BuildContext context, BookSourceEditViewModel notifier) {
    // TODO: 验证并保存书源
    notifier.saveSource();

    if (!context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('书源已保存')));
    Navigator.pop(context);
  }

  /// 处理菜单操作
  void _handleMenuAction(
    BuildContext context,
    String action,
    BookSourceEditViewModel notifier,
  ) {
    switch (action) {
      case 'test':
        // TODO: 测试书源
        break;
      case 'debug':
        // TODO: 调试书源
        break;
      case 'format':
        // TODO: 格式化 JSON
        break;
    }
  }
}
