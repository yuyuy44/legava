import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'book_source_debug_view_model.dart';

/// 书源调试页面 - 对应原 Android 项目的 BookSourceDebugActivity.kt
class BookSourceDebugScreen extends ConsumerStatefulWidget {
  final String bookSourceUrl;

  const BookSourceDebugScreen({super.key, required this.bookSourceUrl});

  @override
  ConsumerState<BookSourceDebugScreen> createState() =>
      _BookSourceDebugScreenState();
}

class _BookSourceDebugScreenState extends ConsumerState<BookSourceDebugScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    // 初始化调试
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(bookSourceDebugProvider.notifier).init(widget.bookSourceUrl);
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
    final state = ref.watch(bookSourceDebugProvider);
    final notifier = ref.read(bookSourceDebugProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text('书源调试'),
        actions: [
          IconButton(
            icon: const Icon(Icons.clear),
            onPressed: () {
              notifier.clearLogs();
            },
            tooltip: '清空日志',
          ),
        ],
      ),
      body: Column(
        children: [
          // 搜索框（对应原项目 initSearchView Line 70-85）
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: '输入搜索关键词',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.send),
                  onPressed: () {
                    final keyword = _searchController.text.trim();
                    if (keyword.isNotEmpty) {
                      notifier.startDebug(keyword);
                    }
                  },
                ),
                border: const OutlineInputBorder(),
              ),
              onSubmitted: (value) {
                if (value.trim().isNotEmpty) {
                  notifier.startDebug(value.trim());
                }
              },
            ),
          ),

          // 加载状态
          if (state.isLoading)
            const LinearProgressIndicator()
          else if (state.error != null)
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Text(
                state.error!,
                style: const TextStyle(color: Colors.red),
              ),
            ),

          // 调试日志列表（对应原项目 RecyclerView + Adapter）
          Expanded(
            child: state.logs.isEmpty
                ? const Center(child: Text('等待调试...'))
                : ListView.builder(
                    controller: _scrollController,
                    itemCount: state.logs.length,
                    itemBuilder: (context, index) {
                      final log = state.logs[index];
                      return _DebugLogItem(log: log);
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

/// 调试日志项 Widget
class _DebugLogItem extends StatelessWidget {
  final DebugLogItem log;

  const _DebugLogItem({required this.log});

  @override
  Widget build(BuildContext context) {
    // 根据状态设置颜色
    Color textColor;
    IconData? icon;

    switch (log.state) {
      case -1: // 错误
        textColor = Colors.red;
        icon = Icons.error;
        break;
      case 1000: // 完成
        textColor = Colors.green;
        icon = Icons.check_circle;
        break;
      default: // 正常
        textColor =
            Theme.of(context).textTheme.bodyMedium?.color ?? Colors.black;
        icon = Icons.info;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: textColor),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              log.message,
              style: TextStyle(color: textColor, fontFamily: 'monospace'),
            ),
          ),
        ],
      ),
    );
  }
}
