import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // Clipboard
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/data/entities/book_source.dart'; // BookSource
import 'package:legado_flutter/ui/book/search/book_search_activity.dart'; // SearchScreen
import 'package:legado_flutter/ui/book/source/debug/book_source_debug_activity.dart'; // BookSourceDebugScreen
import 'book_source_edit_view_model.dart';

/// 书源编辑界面 - 对应原 Android 项目的 BookSourceEditActivity.kt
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
              _handleMenuAction(context, value, notifier, ref);
            },
            itemBuilder: (context) => [
              const PopupMenuItem<String>(value: 'test', child: Text('测试书源')),
              const PopupMenuItem<String>(value: 'debug', child: Text('调试书源')),
              const PopupMenuItem<String>(value: 'copy', child: Text('复制书源')),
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
  Future<void> _saveSource(
    BuildContext context,
    BookSourceEditViewModel notifier,
  ) async {
    // 验证并保存书源
    final success = await notifier.saveSource();

    if (!context.mounted) return;

    if (success) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('书源已保存')));
      Navigator.pop(context);
    } else {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('保存失败，请检查必填字段')));
    }
  }

  /// 处理菜单操作
  Future<void> _handleMenuAction(
    BuildContext context,
    String action,
    BookSourceEditViewModel notifier,
    WidgetRef ref,
  ) async {
    switch (action) {
      case 'test':
        // 测试书源（对应原项目 Line 157-161）
        await _testSource(context, notifier, ref);
        break;
      case 'debug':
        // 调试书源（对应原项目 Line 130-134）
        await _debugSource(context, notifier, ref);
        break;
      case 'copy':
        // 复制书源（对应原项目 menu_copy_source Line 138）
        _copySource(context, notifier, ref);
        break;
    }
  }

  /// 测试书源（对应原项目 menu_search Line 157-161）
  Future<void> _testSource(
    BuildContext context,
    BookSourceEditViewModel notifier,
    WidgetRef ref,
  ) async {
    // 1. 先保存书源
    final success = await notifier.saveSource();

    if (!context.mounted) return;

    if (!success) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('保存失败，无法测试')));
      return;
    }

    // 2. 构建搜索范围（对应原项目 Line 159: SearchScope(source).toString()）
    final state = ref.read(bookSourceEditViewModelProvider);
    final sourceName = state.bookSourceName.replaceAll(':', '');
    final searchScope = '$sourceName::${state.bookSourceUrl}';

    // 3. 跳转到搜索页面进行测试
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SearchScreen(searchScope: searchScope),
      ),
    );
  }

  /// 调试书源（对应原项目 menu_debug_source Line 130-134）
  Future<void> _debugSource(
    BuildContext context,
    BookSourceEditViewModel notifier,
    WidgetRef ref,
  ) async {
    // 1. 先保存书源
    final success = await notifier.saveSource();

    if (!context.mounted) return;

    if (!success) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('保存失败，无法调试')));
      return;
    }

    // 2. 跳转到书源调试页面
    final state = ref.read(bookSourceEditViewModelProvider);
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => BookSourceDebugScreen(
          bookSourceUrl: state.bookSourceUrl.isEmpty ? '' : state.bookSourceUrl,
        ),
      ),
    );
  }

  /// 复制书源到剪贴板（对应原项目 menu_copy_source Line 138）
  void _copySource(
    BuildContext context,
    BookSourceEditViewModel notifier,
    WidgetRef ref,
  ) {
    try {
      // 1. 获取当前状态
      final state = ref.read(bookSourceEditViewModelProvider);

      // 2. 构建 BookSource 实体
      final bookSource = BookSource(
        bookSourceName: state.bookSourceName,
        bookSourceUrl: state.bookSourceUrl,
        bookSourceGroup: state.bookSourceGroup,
        enabled: state.enabled,
        enabledExplore: state.enabledExplore,
        searchUrl: state.searchUrl.isEmpty ? null : state.searchUrl,
        ruleSearch: notifier.buildSearchRule(),
        ruleExplore: notifier.buildExploreRule(),
        ruleBookInfo: notifier.buildBookInfoRule(),
        ruleToc: notifier.buildTocRule(),
        ruleContent: notifier.buildContentRule(),
      );

      // 3. 序列化为 JSON 字符串（使用 BookSource.toJson）
      final jsonMap = bookSource.toJson();
      final jsonString = const JsonEncoder.withIndent('  ').convert(jsonMap);

      // 4. 复制到剪贴板
      Clipboard.setData(ClipboardData(text: jsonString));

      if (!context.mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('书源已复制到剪贴板')));
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('复制失败: $e')));
    }
  }
}
