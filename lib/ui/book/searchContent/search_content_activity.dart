import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'search_content_view_model.dart';
import 'search_result.dart';

/// 全文搜索界面 - 对应原 Android 项目的 SearchContentActivity
class SearchContentScreen extends ConsumerStatefulWidget {
  final String bookUrl;

  const SearchContentScreen({super.key, required this.bookUrl});

  @override
  ConsumerState<SearchContentScreen> createState() =>
      _SearchContentScreenState();
}

class _SearchContentScreenState extends ConsumerState<SearchContentScreen> {
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();

    // 初始化
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref
          .read(searchContentViewModelProvider.notifier)
          .initBook(widget.bookUrl);
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(searchContentViewModelProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('全文搜索')),
      body: Column(
        children: [
          // 搜索框
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: '输入搜索关键词',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // 搜索中显示停止按钮
                    if (state.isLoading)
                      IconButton(
                        icon: const Icon(Icons.stop_circle),
                        tooltip: '停止搜索',
                        onPressed: () {
                          ref
                              .read(searchContentViewModelProvider.notifier)
                              .cancelSearch();
                        },
                      ),
                    IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchController.clear();
                      },
                    ),
                  ],
                ),
                border: const OutlineInputBorder(),
              ),
              onSubmitted: (value) {
                if (value.isNotEmpty) {
                  ref
                      .read(searchContentViewModelProvider.notifier)
                      .searchContent(value);
                }
              },
            ),
          ),

          // 搜索进度和结果统计
          if (state.isLoading || state.searchResultCounts > 0 || state.searchCancelled)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  if (state.isLoading)
                    Expanded(
                      child: Text(
                        '搜索中 ${state.searchedChapters}/${state.totalChapters} 章...',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                  if (state.searchCancelled)
                    Expanded(
                      child: Text(
                        '搜索已取消',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: Colors.orange,
                        ),
                      ),
                    ),
                  if (!state.isLoading && !state.searchCancelled && state.searchResultCounts > 0)
                    Expanded(
                      child: Text(
                        '找到 ${state.searchResultCounts} 个结果',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                  if (state.isLoading && state.totalChapters > 0)
                    SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                ],
              ),
            ),

          const SizedBox(height: 8),

          // 搜索结果列表
          Expanded(
            child: state.isLoading && state.searchResults.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : state.error != null
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text('错误: ${state.error}'),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: () {
                            ref
                                .read(searchContentViewModelProvider.notifier)
                                .initBook(widget.bookUrl);
                          },
                          child: const Text('重试'),
                        ),
                      ],
                    ),
                  )
                : state.searchResults.isEmpty
                ? Center(
                    child: Text(
                      state.searchCancelled ? '搜索已取消' : '暂无搜索结果',
                    ),
                  )
                : ListView.builder(
                    itemCount: state.searchResults.length,
                    itemBuilder: (context, index) {
                      final result = state.searchResults[index];
                      return _buildSearchResultItem(result);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  /// 构建搜索结果项
  Widget _buildSearchResultItem(SearchResult result) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: ListTile(
        title: Text(
          result.chapterTitle,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          result.resultText,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
        ),
        onTap: () {
          // 跳转到对应章节和位置（对应原项目 SearchContentActivity.openSearchResult Line 241-252）
          // 返回 SearchResult 给调用者（通常是阅读器）
          Navigator.pop(context, result);
        },
      ),
    );
  }
}
