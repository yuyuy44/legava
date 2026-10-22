import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/data/entities/search_book.dart';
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
      // 首帧回调可能晚于页面退出（快速返回 / 被上层 pop）：
      // 此时 ref 已失效，继续 read 会抛 UnmountedRefException。
      if (!mounted) return;
      unawaited(
        ref
            .read(
              exploreViewModelProvider(
                widget.sourceUrl,
                widget.exploreUrl,
              ).notifier,
            )
            .init(widget.exploreName),
      );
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
    final state = ref.read(
      exploreViewModelProvider(widget.sourceUrl, widget.exploreUrl),
    );
    if (!state.isLoading && state.loadMoreStatus != LoadMoreStatus.noMore) {
      unawaited(
        ref
            .read(
              exploreViewModelProvider(
                widget.sourceUrl,
                widget.exploreUrl,
              ).notifier,
            )
            .loadMore(),
      );
    }
  }

  /// 把已加载的发现结果批量加入书架（对应原项目 alertAddLoadedBooksToShelf）
  ///
  /// 空列表时 toast 提示；否则先弹确认框（带上数量），确认后执行批量入库。
  Future<void> _addLoadedBooksToShelf() async {
    final notifier = ref.read(
      exploreViewModelProvider(widget.sourceUrl, widget.exploreUrl).notifier,
    );
    final loaded = notifier.getLoadedBooks();
    if (loaded.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('no_loaded_books_to_add'.getString(context)),
        ),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('add_loaded_books_to_bookshelf'.getString(ctx)),
        content: Text(
          'add_loaded_books_to_bookshelf_message'
              .getString(ctx)
              .replaceAll('%d', loaded.length.toString()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('cancel'.getString(ctx)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('confirm'.getString(ctx)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final result = await notifier.addLoadedBooksToShelf(loaded);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'add_loaded_books_result'
              .getString(context)
              .replaceAll('%1\$d', result.added.toString())
              .replaceAll('%2\$d', result.skipped.toString()),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(
      exploreViewModelProvider(widget.sourceUrl, widget.exploreUrl),
    );
    final notifier = ref.read(
      exploreViewModelProvider(widget.sourceUrl, widget.exploreUrl).notifier,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.exploreName),
        actions: [
          // 已加载结果批量加入书架（对应上游 menu_add_loaded_books）
          IconButton(
            icon: const Icon(Icons.playlist_add),
            tooltip: 'add_loaded_books_to_bookshelf'.getString(context),
            onPressed: _addLoadedBooksToShelf,
          ),
        ],
      ),
      body: state.error != null && state.books.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'error_arg'
                        .getString(context)
                        .replaceAll('%s', state.error.toString()),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => notifier.explore(),
                    child: Text('retry'.getString(context)),
                  ),
                ],
              ),
            )
          : state.books.isEmpty && state.isLoading
          ? const Center(child: CircularProgressIndicator())
          // 原项目不支持下拉刷新，无 refreshLayout
          : ListView.builder(
              controller: _scrollController,
              itemCount: state.books.length + 1,
              itemBuilder: (context, index) {
                if (index == state.books.length) {
                  // 加载更多状态指示器（对应原项目 LoadMoreView）
                  return _buildLoadMoreIndicator(state);
                }

                final book = state.books[index];
                final isInShelf = notifier.isInBookshelf(book);

                // RepaintBoundary 隔离 item 渲染，对齐原项目 RecyclerView ViewHolder
                return RepaintBoundary(child: _buildBookCard(book, isInShelf));
              },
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
        return Padding(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: Text(
              'no_more'.getString(context),
              style: const TextStyle(color: Colors.grey),
            ),
          ),
        );
      case LoadMoreStatus.error:
        return Padding(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: Column(
              children: [
                Text(
                  'load_failed'.getString(context),
                  style: const TextStyle(color: Colors.grey),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => ref
                      .read(
                        exploreViewModelProvider(
                          widget.sourceUrl,
                          widget.exploreUrl,
                        ).notifier,
                      )
                      .loadMore(),
                  child: Text('retry'.getString(context)),
                ),
              ],
            ),
          ),
        );
      case LoadMoreStatus.hasMore:
        return Padding(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: Text(
              'pull_up_load_more'.getString(context),
              style: const TextStyle(color: Colors.grey),
            ),
          ),
        );
    }
  }

  /// 构建书籍列表项（对应原项目 item_search.xml + ExploreShowAdapter.bind）
  Widget _buildBookCard(SearchBook book, bool isInShelf) {
    final kindList = book.getKindList();

    return InkWell(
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
        // 对应原项目 iv_cover 的 margin="8dp"
        padding: const EdgeInsets.all(8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 封面（对应原项目 CoverImageView iv_cover, 80x110dp, margin=8dp）
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: SizedBox(
                width: 80,
                height: 110,
                child: book.coverUrl != null && book.coverUrl!.isNotEmpty
                    ? CachedNetworkImage(
                        imageUrl: book.coverUrl!,
                        fit: BoxFit.cover,
                        placeholder: (context, url) => ColoredBox(
                          color: Theme.of(
                            context,
                          ).colorScheme.surfaceContainerHighest,
                          child: Icon(
                            Icons.book,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                        ),
                        errorWidget: (context, url, error) => ColoredBox(
                          color: Theme.of(
                            context,
                          ).colorScheme.surfaceContainerHighest,
                          child: Icon(
                            Icons.book,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      )
                    : ColoredBox(
                        color: Theme.of(
                          context,
                        ).colorScheme.surfaceContainerHighest,
                        child: Icon(
                          Icons.book,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
              ),
            ),

            // 对应原项目 iv_cover 右侧到信息区域的间距
            const SizedBox(width: 8),

            // 信息区域（对应原项目 LinearLayout，constraintLeft_toRightOf=iv_cover）
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 书名行（对应原项目 tv_name + iv_in_bookshelf）
                  // 原项目: iv_in_bookshelf 在 tv_name 左侧，8x8dp 绿色小圆点
                  // 原项目: tv_name constraintStart_toEndOf=iv_in_bookshelf
                  Row(
                    children: [
                      // 书架标记（对应原项目 CircleImageView iv_in_bookshelf, 8x8dp, 绿色小圆点）
                      if (isInShelf) ...[
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: Colors.green.shade600,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(width: 4),
                      ],
                      // 书名（对应原项目 tv_name, 16sp, singleLine, textColor=primaryText）
                      Expanded(
                        child: Text(
                          book.name,
                          style: const TextStyle(fontSize: 16),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 3),

                  // 下方信息区域（对应原项目 LinearLayout，marginTop=3dp，包含作者/分类/最新章节/简介）
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 作者（对应原项目 tv_author, 12sp, lines=1, textColor=primaryText）
                      // 原项目使用 R.string.author_show 格式: "作者：%s"
                      Text(
                        'author_show'
                            .getString(context)
                            .replaceAll('%s', book.author),
                        style: const TextStyle(fontSize: 12),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),

                      // 分类标签（对应原项目 LabelsBar ll_kind，在 tv_author 下方）
                      if (kindList.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Wrap(
                          spacing: 4,
                          runSpacing: 2,
                          children: kindList.map((kind) {
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: Theme.of(
                                  context,
                                ).colorScheme.secondaryContainer,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                kind,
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
                      ],

                      // 最新章节（对应原项目 tv_lasted, 12sp, lines=1, textColor=primaryText）
                      // 原项目使用 R.string.lasted_show 格式: "最新：%s"
                      if (book.latestChapterTitle != null &&
                          book.latestChapterTitle!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          'lasted_show'
                              .getString(context)
                              .replaceAll('%s', book.latestChapterTitle!),
                          style: const TextStyle(fontSize: 12),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],

                      // 简介（对应原项目 MultilineTextView tv_introduce, 12sp, match_parent 高度填满剩余空间）
                      // 原项目使用 SearchBook.trimIntro(context) 处理，格式: "简介：%s" 或 "简介：暂无简介"
                      if (book.intro != null && book.intro!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          book.trimIntro(
                            nullIntroText: 'intro_show_null'.getString(context),
                            introFormat: 'intro_show'.getString(context),
                          ),
                          style: const TextStyle(fontSize: 12),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
