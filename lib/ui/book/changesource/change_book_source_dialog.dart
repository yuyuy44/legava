import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/data/entities/book.dart';
import 'package:legado_flutter/data/entities/search_book.dart';
import 'package:legado_flutter/data/app_database.dart'; // appDb
import 'package:legado_flutter/helpers/config/app_config.dart'; // AppConfig
import 'package:legado_flutter/helpers/config/source_config.dart'; // SourceConfig
import 'package:legado_flutter/models/web_book/web_book.dart';
import 'package:legado_flutter/ui/book/source/edit/book_source_edit_activity.dart';
import 'change_source_adapter.dart';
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
  bool _loadInfo = false; // 是否加载详情
  bool _loadToc = false; // 是否加载目录
  bool _loadWordCount = true; // 是否加载字数
  // 搜索完成回调（对应原项目 searchFinishCallback）
  Function(bool isEmpty)? _searchFinishCallback;

  @override
  void initState() {
    super.initState();
    _searchController.text = widget.currentBook.name;
    // 从配置加载选项（对应原项目 initMenu Line 130-142）
    _checkAuthor = AppConfig().changeSourceCheckAuthor;
    _loadInfo = AppConfig().changeSourceLoadInfo;
    _loadToc = AppConfig().changeSourceLoadToc;
    _loadWordCount = AppConfig().changeSourceLoadWordCount;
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
      final bookSources = await appDb.bookSourceDao.allEnabled;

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

        // 搜索完成回调（对应原项目 searchFinishCallback Line 86-99）
        _searchFinishCallback?.call(results.isEmpty);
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
            // 标题栏（对应原项目 toolBar）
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
                  // 开始/停止搜索按钮（对应原项目 menu_start_stop）
                  IconButton(
                    icon: Icon(_isLoading ? Icons.stop : Icons.refresh),
                    onPressed: _isLoading ? null : _startSearch,
                  ),
                  // 菜单按钮（对应原项目 toolBar menu）
                  PopupMenuButton<String>(
                    onSelected: (value) => _handleMenuAction(value),
                    itemBuilder: (context) => [
                      // 检查作者（对应原项目 menu_check_author）
                      CheckedPopupMenuItem(
                        value: 'check_author',
                        checked: _checkAuthor,
                        child: const Text('检查作者'),
                      ),
                      // 加载字数（对应原项目 menu_load_word_count）
                      CheckedPopupMenuItem(
                        value: 'load_word_count',
                        checked: _loadWordCount,
                        child: const Text('加载字数'),
                      ),
                      // 加载详情（对应原项目 menu_load_info）
                      CheckedPopupMenuItem(
                        value: 'load_info',
                        checked: _loadInfo,
                        child: const Text('加载详情'),
                      ),
                      // 加载目录（对应原项目 menu_load_toc）
                      CheckedPopupMenuItem(
                        value: 'load_toc',
                        checked: _loadToc,
                        child: const Text('加载目录'),
                      ),
                      const PopupMenuDivider(),
                      // 书源管理（对应原项目 menu_source_manage）
                      const PopupMenuItem(
                        value: 'source_manage',
                        child: Text('书源管理'),
                      ),
                      // 刷新列表（对应原项目 menu_refresh_list）
                      const PopupMenuItem(
                        value: 'refresh_list',
                        child: Text('刷新列表'),
                      ),
                      const PopupMenuDivider(),
                      // 关闭（对应原项目 menu_close）
                      const PopupMenuItem(
                        value: 'close',
                        child: Text('关闭'),
                      ),
                    ],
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

            // 选项和结果统计
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Text('找到 ${_searchResults.length} 个结果'),
                  const Spacer(),
                  if (_isLoading)
                    SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                ],
              ),
            ),

            const Divider(),

            // 搜索结果列表
            Expanded(
              child: _isLoading && _searchResults.isEmpty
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
                        final isChecked = searchBook.origin == widget.currentBook.origin;
                        final bookScore = SourceConfig.getBookScore(
                          searchBook.origin,
                          searchBook.name,
                          searchBook.author,
                        );

                        return ChangeSourceAdapter(
                          searchBook: searchBook,
                          isChecked: isChecked,
                          bookScore: bookScore,
                          onTap: () => _selectSource(searchBook),
                          onLongPress: () => _showLongPressMenu(searchBook),
                          onViewSource: () {
                            Navigator.pop(context);
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (context) => BookSourceEditActivity(
                                  bookSourceUrl: searchBook.origin,
                                ),
                              ),
                            );
                          },
                          onEditSource: () {
                            Navigator.pop(context);
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (context) => BookSourceEditActivity(
                                  bookSourceUrl: searchBook.origin,
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  /// 处理菜单操作（对应原项目 onMenuItemClick）
  void _handleMenuAction(String action) {
    switch (action) {
      case 'check_author':
        setState(() {
          _checkAuthor = !_checkAuthor;
        });
        AppConfig().changeSourceCheckAuthor = _checkAuthor;
        _startSearch();
        break;
      case 'load_word_count':
        setState(() {
          _loadWordCount = !_loadWordCount;
        });
        AppConfig().changeSourceLoadWordCount = _loadWordCount;
        break;
      case 'load_info':
        setState(() {
          _loadInfo = !_loadInfo;
        });
        AppConfig().changeSourceLoadInfo = _loadInfo;
        break;
      case 'load_toc':
        setState(() {
          _loadToc = !_loadToc;
        });
        AppConfig().changeSourceLoadToc = _loadToc;
        break;
      case 'source_manage':
        Navigator.of(context).pushNamed('/book/source/manage');
        break;
      case 'refresh_list':
        _startSearch();
        break;
      case 'close':
        Navigator.pop(context);
        break;
    }
  }

  /// 长按菜单（对应原项目 ChangeBookSourceAdapter 长按菜单，包含置顶/置底/评分）
  void _showLongPressMenu(SearchBook searchBook) {
    final bookScore = SourceConfig.getBookScore(
      searchBook.origin,
      searchBook.name,
      searchBook.author,
    );

    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 置顶（对应原项目 topSource）
            ListTile(
              leading: const Icon(Icons.arrow_upward),
              title: const Text('置顶'),
              onTap: () {
                Navigator.pop(context);
                _topSource(searchBook);
              },
            ),
            // 置底（对应原项目 bottomSource）
            ListTile(
              leading: const Icon(Icons.arrow_downward),
              title: const Text('置底'),
              onTap: () {
                Navigator.pop(context);
                _bottomSource(searchBook);
              },
            ),
            const Divider(),
            // 好评（对应原项目 setBookScore 1）
            ListTile(
              leading: Icon(
                Icons.thumb_up,
                color: bookScore > 0 ? Colors.red : null,
              ),
              title: const Text('好评'),
              onTap: () {
                Navigator.pop(context);
                _setBookScore(searchBook, 1);
              },
            ),
            // 差评（对应原项目 setBookScore -1）
            ListTile(
              leading: Icon(
                Icons.thumb_down,
                color: bookScore < 0 ? Colors.blue : null,
              ),
              title: const Text('差评'),
              onTap: () {
                Navigator.pop(context);
                _setBookScore(searchBook, -1);
              },
            ),
            // 取消评分（对应原项目 setBookScore 0）
            if (bookScore != 0)
              ListTile(
                leading: const Icon(Icons.remove_circle_outline),
                title: const Text('取消评分'),
                onTap: () {
                  Navigator.pop(context);
                  _setBookScore(searchBook, 0);
                },
              ),
          ],
        ),
      ),
    );
  }

  /// 置顶书源（对应原项目 ChangeBookSourceViewModel.topSource）
  void _topSource(SearchBook searchBook) {
    setState(() {
      _searchResults.remove(searchBook);
      _searchResults.insert(0, searchBook);
    });
  }

  /// 置底书源（对应原项目 ChangeBookSourceViewModel.bottomSource）
  void _bottomSource(SearchBook searchBook) {
    setState(() {
      _searchResults.remove(searchBook);
      _searchResults.add(searchBook);
    });
  }

  /// 设置书源评分（对应原项目 ChangeBookSourceViewModel.setBookScore）
  void _setBookScore(SearchBook searchBook, int score) {
    SourceConfig.setBookScore(
      searchBook.origin,
      searchBook.name,
      searchBook.author,
      score,
    );
    setState(() {});
  }
}
