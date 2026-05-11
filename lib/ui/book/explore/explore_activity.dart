import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
    if (!state.isLoading && state.error == null) {
      ref.read(exploreViewModelProvider.notifier).loadMore();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(exploreViewModelProvider);
    final notifier = ref.read(exploreViewModelProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: Text(widget.exploreName)),
      body: state.error != null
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
                await notifier.explore();
              },
              child: ListView.builder(
                controller: _scrollController,
                itemCount: state.books.length + (state.isLoading ? 1 : 0),
                itemBuilder: (context, index) {
                  if (index == state.books.length) {
                    // 加载更多指示器
                    return const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }

                  final book = state.books[index];
                  final isInShelf = notifier.isInBookshelf(book);

                  return ListTile(
                    leading: CircleAvatar(
                      backgroundImage:
                          book.coverUrl != null && book.coverUrl!.isNotEmpty
                          ? NetworkImage(book.coverUrl!)
                          : null,
                      child: book.coverUrl == null || book.coverUrl!.isEmpty
                          ? Text(book.name.substring(0, 1))
                          : null,
                    ),
                    title: Row(
                      children: [
                        Expanded(child: Text(book.name)),
                        if (isInShelf)
                          const Icon(
                            Icons.check_circle,
                            color: Colors.green,
                            size: 16,
                          ),
                      ],
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('作者: ${book.author}'),
                        if (book.kind != null && book.kind!.isNotEmpty)
                          Text('分类: ${book.kind}'),
                        if (book.wordCount != null)
                          Text('字数: ${book.wordCount}'),
                      ],
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      // 跳转到书籍详情页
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
                  );
                },
              ),
            ),
    );
  }
}
