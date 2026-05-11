import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'book_source_debug_view_model.dart';
import 'book_source_debug_log_adapter.dart';

/// 书源调试界面 - 对应原 Android 项目的 BookSourceDebugActivity.kt
///
/// TODO: 需要实现完整的书源调试功能
/// 包括：搜索框、调试日志显示、二维码扫描等
class BookSourceDebugActivity extends ConsumerStatefulWidget {
  final String? sourceUrl;

  const BookSourceDebugActivity({super.key, this.sourceUrl});

  @override
  ConsumerState<BookSourceDebugActivity> createState() =>
      _BookSourceDebugActivityState();
}

class _BookSourceDebugActivityState extends ConsumerState<BookSourceDebugActivity> {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();

    // 初始化书源（对应原项目 Line 50-52）
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(bookSourceDebugViewModelProvider.notifier).init(widget.sourceUrl);
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(bookSourceDebugViewModelProvider);
    final notifier = ref.read(bookSourceDebugViewModelProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text('书源调试'),
        actions: [
          // 帮助按钮
          IconButton(
            icon: const Icon(Icons.help_outline),
            onPressed: () {
              // TODO: 显示帮助信息
              _showHelpDialog(context);
            },
          ),
          // 更多操作菜单
          PopupMenuButton<String>(
            onSelected: (value) {
              _handleMenuAction(context, value, notifier);
            },
            itemBuilder: (context) => [
              const PopupMenuItem<String>(value: 'clear', child: Text('清空日志')),
              const PopupMenuItem<String>(value: 'export', child: Text('导出日志')),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // 搜索框（对应原项目 Line 70-86）
          _buildSearchBar(context, notifier),
          const Divider(height: 1),
          // 调试日志列表
          Expanded(child: _buildLogList(context, state)),
        ],
      ),
      floatingActionButton: state.isLoading
          ? null
          : FloatingActionButton(
              onPressed: () {
                // TODO: 扫描二维码
              },
              child: const Icon(Icons.qr_code_scanner),
            ),
    );
  }

  /// 构建搜索栏
  Widget _buildSearchBar(
    BuildContext context,
    BookSourceDebugViewModel notifier,
  ) {
    return Padding(
      padding: const EdgeInsets.all(8.0),
      child: TextField(
        controller: _searchController,
        decoration: InputDecoration(
          hintText: '输入测试关键词',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: IconButton(
            icon: const Icon(Icons.clear),
            onPressed: () {
              _searchController.clear();
            },
          ),
          border: const OutlineInputBorder(),
        ),
        onSubmitted: (query) {
          if (query.trim().isNotEmpty) {
            notifier.startDebug(query.trim());
          }
        },
      ),
    );
  }

  /// 构建日志列表
  Widget _buildLogList(BuildContext context, BookSourceDebugState state) {
    if (state.isLoading && state.logs.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (state.logs.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.bug_report, size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            Text('暂无调试日志', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text('输入关键词开始调试', style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      );
    }

    return ListView.builder(
      controller: _scrollController,
      itemCount: state.logs.length,
      itemBuilder: (context, index) {
        return BookSourceDebugLogAdapter(log: state.logs[index]);
      },
    );
  }

  /// 处理菜单操作
  void _handleMenuAction(
    BuildContext context,
    String action,
    BookSourceDebugViewModel notifier,
  ) {
    switch (action) {
      case 'clear':
        // TODO: 清空日志
        break;
      case 'export':
        // TODO: 导出日志
        break;
    }
  }

  /// 显示帮助对话框
  void _showHelpDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('书源调试帮助'),
        content: const SingleChildScrollView(
          child: Text(
            '书源调试功能说明：\n\n'
            '1. 输入搜索关键词，点击搜索或按回车开始调试\n'
            '2. 调试过程中会实时显示日志\n'
            '3. 不同状态的日志用不同颜色标识：\n'
            '   - 搜索阶段（state=10）\n'
            '   - 书籍列表阶段（state=20）\n'
            '   - 目录阶段（state=30）\n'
            '   - 正文阶段（state=40）\n\n'
            '注意：调试功能需要在 Web 端配合使用。',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }
}
