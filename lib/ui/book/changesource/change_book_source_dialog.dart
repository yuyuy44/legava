import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/data/entities/book.dart';
import 'package:legado_flutter/data/entities/search_book.dart';
import 'package:legado_flutter/data/app_database.dart'; // appDb
import 'package:legado_flutter/models/web_book/web_book.dart';
import '../info/book_info_view_model.dart';

/// 换源对话框 - 对应原 Android 项目的 ChangeBookSourceDialog
class ChangeSourceDialog extends ConsumerStatefulWidget {
  final Book currentBook;

  const ChangeSourceDialog({super.key, required this.currentBook});

  @override
  ConsumerState<ChangeSourceDialog> createState() => _ChangeSourceDialogState();
}

class _ChangeSourceDialogState extends ConsumerState<ChangeSourceDialog> {
  final TextEditingController _searchController = TextEditingController();
  List<SearchBook> _searchResults = [];
  bool _isLoading = false;
  String? _error;
  bool _checkAuthor = true; // 是否检查作者

  @override
  void initState() {
    super.initState();
    _searchController.text = widget.currentBook.name;
    // 自动开始搜索
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startSearch();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// 开始搜索
  Future<void> _startSearch() async {
    if (_searchController.text.isEmpty) return;

    setState(() {
      _isLoading = true;
      _error = null;
      _searchResults = [];
    });

    try {
      // 获取所有启用的书源
      final bookSources = await appDb.bookSourceDao.getAllEnabled();

      if (bookSources.isEmpty) {
        setState(() {
          _error = '没有启用的书源';
          _isLoading = false;
        });
        return;
      }

      final results = <SearchBook>[];

      // 并发搜索所有书源
      await Future.wait(
        bookSources.map((source) async {
          try {
            final searchBooks = await WebBook.searchBookAwait(
              source,
              _searchController.text,
            );

            // 如果启用作者检查，过滤不匹配的作者
            if (_checkAuthor && widget.currentBook.author.isNotEmpty) {
              for (final book in searchBooks) {
                if (_isAuthorMatch(book.author, widget.currentBook.author)) {
                  results.add(book);
                }
              }
            } else {
              results.addAll(searchBooks);
            }
          } catch (e) {
            // 忽略单个书源的错误
          }
        }),
      );

      if (mounted) {
        setState(() {
          _searchResults = results;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = '搜索失败: $e';
          _isLoading = false;
        });
      }
    }
  }

  /// 检查作者是否匹配
  bool _isAuthorMatch(String? searchAuthor, String currentAuthor) {
    if (searchAuthor == null || searchAuthor.isEmpty) return false;

    // 简化匹配逻辑：检查是否包含
    return searchAuthor.contains(currentAuthor) ||
        currentAuthor.contains(searchAuthor);
  }

  /// 选择书源并加载详细信息
  Future<void> _selectSource(SearchBook searchBook) async {
    final navigator = Navigator.of(context);
    final notifier = ref.read(bookInfoProvider.notifier);

    // 显示加载对话框
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(
        child: Card(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text('加载中...'),
              ],
            ),
          ),
        ),
      ),
    );

    try {
      // 获取书源
      final bookSource = await appDb.bookSourceDao.getBookSource(
        searchBook.origin,
      );
      if (bookSource == null) {
        if (mounted) {
          Navigator.pop(context); // 关闭加载对话框
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('书源不存在')));
        }
        return;
      }

      // 获取书籍详细信息
      final book = searchBook.toBook();
      final updatedBook = await WebBook.getBookInfoAwait(bookSource, book);

      // 获取章节列表
      final chapterList = await WebBook.getChapterListAwait(
        bookSource,
        updatedBook,
      );

      if (mounted) {
        Navigator.pop(context); // 关闭加载对话框

        // 调用换源
        await notifier.changeToSource(bookSource, updatedBook, chapterList);

        if (!mounted) return;

        // 关闭对话框
        navigator.pop(true);

        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('换源成功')));
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context); // 关闭加载对话框
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('换源失败: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: SizedBox(
        width: MediaQuery.of(context).size.width * 0.9,
        height: MediaQuery.of(context).size.height * 0.8,
        child: Column(
          children: [
            // 标题栏
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primaryContainer,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(12),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.currentBook.name,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        Text(
                          widget.currentBook.author,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),

            // 搜索栏
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      decoration: InputDecoration(
                        hintText: '搜索书名',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear),
                                onPressed: () {
                                  _searchController.clear();
                                  _startSearch();
                                },
                              )
                            : null,
                        border: const OutlineInputBorder(),
                      ),
                      onSubmitted: (_) => _startSearch(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: _isLoading ? null : _startSearch,
                    icon: const Icon(Icons.search),
                    label: const Text('搜索'),
                  ),
                ],
              ),
            ),

            // 选项
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Checkbox(
                    value: _checkAuthor,
                    onChanged: (value) {
                      setState(() {
                        _checkAuthor = value ?? true;
                      });
                      _startSearch();
                    },
                  ),
                  const Text('检查作者'),
                  const Spacer(),
                  Text('找到 ${_searchResults.length} 个结果'),
                ],
              ),
            ),

            const Divider(),

            // 搜索结果列表
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.error_outline,
                            size: 48,
                            color: Theme.of(context).colorScheme.error,
                          ),
                          const SizedBox(height: 16),
                          Text(_error!),
                          const SizedBox(height: 16),
                          ElevatedButton(
                            onPressed: _startSearch,
                            child: const Text('重试'),
                          ),
                        ],
                      ),
                    )
                  : _searchResults.isEmpty
                  ? const Center(child: Text('暂无搜索结果'))
                  : ListView.builder(
                      itemCount: _searchResults.length,
                      itemBuilder: (context, index) {
                        final searchBook = _searchResults[index];
                        return ListTile(
                          leading: CircleAvatar(
                            backgroundColor: Theme.of(
                              context,
                            ).colorScheme.primaryContainer,
                            child: Text(
                              '${index + 1}',
                              style: TextStyle(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onPrimaryContainer,
                              ),
                            ),
                          ),
                          title: Text(searchBook.name),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('作者: ${searchBook.author}'),
                              Text('书源: ${searchBook.originName}'),
                              if (searchBook.latestChapterTitle != null)
                                Text('最新: ${searchBook.latestChapterTitle}'),
                            ],
                          ),
                          trailing: const Icon(
                            Icons.arrow_forward_ios,
                            size: 16,
                          ),
                          onTap: () => _selectSource(searchBook),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
