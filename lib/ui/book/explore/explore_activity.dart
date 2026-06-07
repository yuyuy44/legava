import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/data/entities/search_book.dart';
import 'explore_view_model.dart';
import '../info/book_info_activity.dart';

/// 发现页界面 - 对应原 Android 项目的 ExploreShowActivity
class ExploreActivity extends ConsumerStatefulWidget {
  final String sourceUrl;
  final String exploreUrl;
  final String exploreName;

  const ExploreActivity({
    super.key,
    required this.sourceUrl,
    required this.exploreUrl,
    required this.exploreName,
  });

  @override
  ConsumerState<ExploreActivity> createState() => _ExploreActivityState();
}

class _ExploreActivityState extends ConsumerState<ExploreActivity> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();

    // 初始化
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref
          .read(exploreViewModelProvider.notifier)
          .init(widget.sourceUrl, widget.exploreUrl, widget.exploreName);
    });

    // 监听滚动到底部
    _scrollController.addListener(() {
      if (_scrollController.position.pixels >=
          _scrollController.position.maxScrollExtent - 200) {
        _loadMore();
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _loadMore() {
    final state = ref.read(exploreViewModelProvider);
    if (!state.isLoading && state.loadMoreStatus != LoadMoreStatus.noMore) {
      ref.read(exploreViewModelProvider.notifier).loadMore();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(exploreViewModelProvider);
    final notifier = ref.read(exploreViewModelProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: Text(widget.exploreName)),
      body: state.error != null && state.books.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('错误: ${state.error}'),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => notifier.explore(),
                    child: const Text('重试'),
                  ),
                ],
              ),
            )
          : state.books.isEmpty && state.isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () async {
                await notifier.init(
                  widget.sourceUrl,
                  widget.exploreUrl,
                  widget.exploreName,
                );
              },
              child: ListView.builder(
                controller: _scrollController,
                itemCount: state.books.length + 1,
                itemBuilder: (context, index) {
                  if (index == state.books.length) {
                    // 加载更多状态指示器（对应原项目 LoadMoreView）
                    return _buildLoadMoreIndicator(state);
                  }

                  final book = state.books[index];
                  final isInShelf = notifier.isInBookshelf(book);

                  return _buildBookCard(book, isInShelf);
                },
              ),
            ),
    );
  }

  /// 构建加载更多状态指示器（对应原项目 LoadMoreView）
  Widget _buildLoadMoreIndicator(ExploreState state) {
    switch (state.loadMoreStatus) {
      case LoadMoreStatus.loading:
        return const Padding(
          padding: EdgeInsets.all(16),
          child: Center(child: CircularProgressIndicator()),
        );
      case LoadMoreStatus.noMore:
        return const Padding(
          padding: EdgeInsets.all(16),
          child: Center(
            child: Text(
              '没有更多了',
              style: TextStyle(color: Colors.grey),
            ),
          ),
        );
      case LoadMoreStatus.error:
        return Padding(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: Column(
              children: [
                const Text(
                  '加载失败',
                  style: TextStyle(color: Colors.grey),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => ref
                      .read(exploreViewModelProvider.notifier)
                      .loadMore(),
                  child: const Text('重试'),
                ),
              ],
            ),
          ),
        );
      case LoadMoreStatus.hasMore:
        return const Padding(
          padding: EdgeInsets.all(16),
          child: Center(
            child: Text(
              '上拉加载更多',
              style: TextStyle(color: Colors.grey),
            ),
          ),
        );
    }
  }

  /// 构建书籍卡片（对应原项目 item_search 布局）
  Widget _buildBookCard(SearchBook book, bool isInShelf) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => BookInfoActivity(
                name: book.name,
                author: book.author,
                bookUrl: book.bookUrl,
              ),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 封面
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: book.coverUrl != null && book.coverUrl!.isNotEmpty
                    ? Image.network(
                        book.coverUrl!,
                        width: 80,
                        height: 110,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return Container(
                            width: 80,
                            height: 110,
                            color: Theme.of(
                              context,
                            ).colorScheme.surfaceContainerHighest,
                            child: Icon(
                              Icons.book,
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                            ),
                          );
                        },
                      )
                    : Container(
                        width: 80,
                        height: 110,
                        color: Theme.of(
                          context,
                        ).colorScheme.surfaceContainerHighest,
                        child: Icon(
                          Icons.book,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
              ),

              const SizedBox(width: 12),

              // 信息区域
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 书名 + 书架标记
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            book.name,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (isInShelf)
                          const Icon(
                            Icons.check_circle,
                            color: Colors.green,
                            size: 16,
                          ),
                      ],
                    ),

                    const SizedBox(height: 4),

                    // 作者
                    Text(
                      book.author,
                      style: TextStyle(
                        fontSize: 13,
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: 0.7),
                      ),
                    ),

                    const SizedBox(height: 4),

                    // 分类标签列表（对应原项目 getKindList）
                    if (book.getKindList().isNotEmpty)
                      Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        children: book.getKindList().map((tag) {
                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Theme.of(
                                context,
                              ).colorScheme.secondaryContainer,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              tag,
                              style: TextStyle(
                                fontSize: 11,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSecondaryContainer,
                              ),
                            ),
                          );
                        }).toList(),
                      ),

                    const SizedBox(height: 4),

                    // 最新章节（对应原项目 latestChapterTitle）
                    if (book.latestChapterTitle != null &&
                        book.latestChapterTitle!.isNotEmpty)
                      Text(
                        book.latestChapterTitle!,
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(
                            context,
                          ).colorScheme.onSurface.withValues(alpha: 0.6),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),

                    const SizedBox(height: 4),

                    // 简介（对应原项目 intro）
                    if (book.intro != null && book.intro!.isNotEmpty)
                      Text(
                        book.intro!,
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(
                            context,
                          ).colorScheme.onSurface.withValues(alpha: 0.6),
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
