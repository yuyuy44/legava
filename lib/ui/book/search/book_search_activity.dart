import 'package:flutter/material.dart';
// debugPrint
import 'package:flutter_riverpod/flutter_riverpod.dart'; // ConsumerState, ConsumerStatefulWidget, ref
import 'package:legado_flutter/constants/book_type.dart'; // BookType
import 'package:legado_flutter/data/app_database.dart'; // appDb
import 'package:legado_flutter/data/entities/book.dart'; // Book
import 'package:legado_flutter/data/entities/search_book.dart';
import 'package:legado_flutter/data/entities/search_keyword.dart'; // SearchKeyword
import 'package:legado_flutter/helpers/config/app_config.dart'; // AppConfig
import 'package:legado_flutter/models/web_book/search_model.dart'; // SearchModelNotifier, searchModelProvider
import 'package:legado_flutter/ui/book/info/book_info_activity.dart'; // BookInfoActivity
import 'package:legado_flutter/ui/book/changesource/change_book_source_dialog.dart'; // ChangeSourceDialog
import 'package:legado_flutter/ui/book/source/manage/book_source_activity.dart'; // BookSourceManageScreen
import 'search_scope.dart'; // SearchScope
import 'search_scope_dialog.dart'; // SearchScopeDialog

/// 书籍搜索界面 - 对应原 Android 项目的 SearchActivity
class SearchScreen extends ConsumerStatefulWidget {
  final String? searchScope; // 搜索范围（对应原项目 Line 329-331）

  const SearchScreen({super.key, this.searchScope});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  List<SearchBook> _searchResults = [];
  List<Book> _bookshelfResults = []; // 书架搜索结果（对应原项目 bookAdapter）
  List<String> _searchHistory = [];
  bool _isSearching = false;
  bool _showHistory = true;
  late SearchScope _searchScope; // 搜索范围（对应原项目 SearchScope）
  // 按书名+作者分组统计源数量（对应原项目 SearchAdapter 中的源数量显示）
  Map<String, int> _sourceCountMap = {};

  @override
  void initState() {
    super.initState();
    // 初始化搜索范围（对应原项目 SearchActivity.receiptIntent Line 329-331）
    _searchScope = SearchScope(AppConfig().searchScope);
    if (widget.searchScope != null && widget.searchScope!.isNotEmpty) {
      _searchScope.update(widget.searchScope!, postValue: false);
    }
    _loadSearchHistory();
  }

  Future<void> _loadSearchHistory() async {
    try {
      // 从数据库加载搜索历史，按使用时间排序（对应原项目 Line 394）
      final keywords = await appDb.searchKeywordDao.all;

      if (mounted) {
        setState(() {
          _searchHistory = keywords.map((k) => k.word).toList();
        });
      }
    } catch (e) {
      debugPrint('加载搜索历史失败: $e');
    }
  }

  Future<void> _performSearch(String keyword) async {
    if (keyword.isEmpty) return;

    setState(() {
      _isSearching = true;
      _showHistory = false;
      _searchResults = []; // 清空之前的结果
      _sourceCountMap = {}; // 清空源数量统计
    });

    // 提前捕获 ScaffoldMessenger（避免 async gap 问题）
    final messenger = ScaffoldMessenger.of(context);

    try {
      // 1. 获取搜索范围对应的书源列表（对应原项目 SearchScope.getBookSourceParts）
      final sources = await _searchScope.getBookSourceParts();

      if (sources.isEmpty) {
        if (!context.mounted) return;
        messenger.showSnackBar(const SnackBar(content: Text('没有启用的书源')));
        setState(() {
          _isSearching = false;
        });
        return;
      }

      // 2. 获取 SearchModelNotifier（对应原项目 SearchViewModel.searchModel）
      final searchModel = ref.read(searchModelProvider.notifier);

      // 3. 设置搜索成功回调（对应原项目 SearchModel.CallBack.onSearchSuccess）
      searchModel.onSearchSuccess = (results) {
        if (!context.mounted) return;
        // 统计每个书名+作者的源数量（对应原项目 SearchAdapter 中的源数量显示）
        final countMap = <String, int>{};
        for (final book in results) {
          final key = '${book.name}-${book.author}';
          countMap[key] = (countMap[key] ?? 0) + 1;
        }
        setState(() {
          _searchResults = results;
          _sourceCountMap = countMap;
        });
      };

      // 4. 开始搜索（对应原项目 SearchModel.search Line 53-75）
      await searchModel.search(
        keyword,
        sources,
        page: 1,
        precision: AppConfig().precisionSearch, // 精确搜索模式
      );

      if (!context.mounted) return;

      // 5. 搜索完成
      setState(() {
        _isSearching = false;
      });

      // 6. 搜索结束空结果提示（对应原项目 searchFinishLiveData.observe Line 437-457）
      if (_searchResults.isEmpty && !_searchScope.isAll()) {
        final precisionSearch = AppConfig().precisionSearch;
        final displayScope = _searchScope.displayNames.join(', ');
        if (precisionSearch) {
          _showEmptyResultDialog(
            '$displayScope 分组搜索结果为空，是否关闭精准搜索？',
            onConfirm: () {
              AppConfig().precisionSearch = false;
              setState(() {
                _isSearching = true;
              });
              _performSearch(keyword);
            },
          );
        } else {
          _showEmptyResultDialog(
            '$displayScope 分组搜索结果为空，是否切换到全部分组？',
            onConfirm: () {
              _searchScope.update('');
              setState(() {
                _isSearching = true;
              });
              _performSearch(keyword);
            },
          );
        }
      }

      // 7. 保存搜索历史
      _saveSearchHistory(keyword);
    } catch (e) {
      debugPrint('搜索失败: $e');
      if (!context.mounted) return;
      setState(() {
        _isSearching = false;
      });
      messenger.showSnackBar(SnackBar(content: Text('搜索失败: $e')));
    }
  }

  /// 搜索结束空结果提示对话框（对应原项目 searchFinishLiveData.observe Line 437-457）
  void _showEmptyResultDialog(String message, {required VoidCallback onConfirm}) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('搜索结果为空'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('否'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              onConfirm();
            },
            child: const Text('是'),
          ),
        ],
      ),
    );
  }

  /// 搜索书架（对应原项目 upHistory Line 374-390）
  Future<void> _searchBookshelf(String keyword) async {
    if (keyword.isEmpty) {
      if (mounted) {
        setState(() {
          _bookshelfResults = [];
        });
      }
      return;
    }

    try {
      // 从 BookDao 搜索书架中的书籍（对应原项目 appDb.bookDao.flowSearch(key)）
      // 注意：flowSearch 返回 Stream，这里使用 first 获取第一个值
      final books = await appDb.bookDao.flowSearch(keyword).first;

      if (mounted) {
        setState(() {
          _bookshelfResults = books;
        });
      }
    } catch (e) {
      debugPrint('搜索书架失败: $e');
    }
  }

  Future<void> _saveSearchHistory(String keyword) async {
    try {
      // 检查是否已存在
      final existingKeyword = await appDb.searchKeywordDao.get(keyword);

      if (existingKeyword != null) {
        // 如果已存在，增加使用次数并更新最后使用时间
        existingKeyword.incrementUsage();
        await appDb.searchKeywordDao.insertKeyword(keyword: existingKeyword);
      } else {
        // 如果不存在，创建新的搜索关键词
        final newKeyword = SearchKeyword(
          word: keyword,
          usage: 1,
          lastUseTime: DateTime.now().millisecondsSinceEpoch,
        );
        await appDb.searchKeywordDao.insertKeyword(keyword: newKeyword);
      }

      // 更新本地列表（最多保留 20 条）
      if (mounted) {
        setState(() {
          _searchHistory.remove(keyword); // 先移除旧的
          _searchHistory.insert(0, keyword); // 插入到最前面
          if (_searchHistory.length > 20) {
            _searchHistory = _searchHistory.take(20).toList();
          }
        });
      }
    } catch (e) {
      debugPrint('保存搜索历史失败: $e');
    }
  }

  void _clearHistory() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('清除历史'),
        content: const Text('确定要清除所有搜索历史吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () async {
              final navigator = Navigator.of(context);
              try {
                // 从数据库删除所有搜索历史
                await appDb.searchKeywordDao.deleteAll();

                if (mounted) {
                  setState(() {
                    _searchHistory.clear();
                  });
                  navigator.pop();
                }
              } catch (e) {
                debugPrint('清除搜索历史失败: $e');
                if (mounted) {
                  navigator.pop();
                }
              }
            },
            child: const Text('清除'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _searchController,
          focusNode: _searchFocusNode,
          decoration: const InputDecoration(
            hintText: '搜索书籍、作者',
            border: InputBorder.none,
            hintStyle: TextStyle(color: Colors.white70),
          ),
          style: const TextStyle(color: Colors.white),
          onChanged: (value) {
            // 输入变化时自动搜索书架（对应原项目 upHistory Line 374-390）
            final keyword = value.trim();
            if (keyword.isEmpty) {
              setState(() {
                _showHistory = true;
                _bookshelfResults = [];
              });
            } else {
              setState(() {
                _showHistory = true;
              });
              _searchBookshelf(keyword);
            }
          },
          onSubmitted: _performSearch,
        ),
        actions: [
          if (_searchController.text.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.clear),
              onPressed: () {
                _searchController.clear();
                setState(() {
                  _showHistory = true;
                  _searchResults.clear();
                  _bookshelfResults.clear(); // 清空书架搜索结果
                });
              },
            ),
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () {
              _performSearch(_searchController.text);
            },
          ),
          // 菜单（对应原项目 book_search.xml 菜单项）
          PopupMenuButton<String>(
            onSelected: (value) => _handleMenuAction(value),
            itemBuilder: (context) => [
              // 精确搜索开关（对应原项目 menu_precision_search）
              CheckedPopupMenuItem(
                value: 'precision_search',
                checked: AppConfig().precisionSearch,
                child: const Text('精确搜索'),
              ),
              // 书源管理（对应原项目 menu_source_manage）
              const PopupMenuItem(
                value: 'source_manage',
                child: Text('书源管理'),
              ),
              // 搜索范围（对应原项目 menu_search_scope）
              PopupMenuItem(
                value: 'search_scope',
                child: Text(
                  _searchScope.isAll()
                      ? '搜索范围: 全部书源'
                      : '搜索范围: ${_searchScope.displayNames.join(', ')}',
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // 进度条
          if (_isSearching) const LinearProgressIndicator(),

          // 内容区域
          Expanded(
            child: _showHistory ? _buildHistoryView() : _buildSearchResults(),
          ),
        ],
      ),
      floatingActionButton: _isSearching
          ? FloatingActionButton(
              onPressed: () {
                setState(() {
                  _isSearching = false;
                });
              },
              backgroundColor: Colors.red,
              child: const Icon(Icons.stop),
            )
          : null,
    );
  }

  /// 处理菜单操作（对应原项目 SearchActivity.onOptionsItemSelected）
  void _handleMenuAction(String action) {
    switch (action) {
      case 'precision_search':
        AppConfig().precisionSearch = !AppConfig().precisionSearch;
        setState(() {});
        break;
      case 'source_manage':
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => const BookSourceManageScreen(),
          ),
        );
        break;
      case 'search_scope':
        _showSearchScopeDialog();
        break;
    }
  }

  /// 显示搜索范围对话框（对应原项目 alertSearchScope）
  void _showSearchScopeDialog() {
    showDialog(
      context: context,
      builder: (context) => SearchScopeDialog(
        currentScope: _searchScope,
        onConfirm: (scope) {
          setState(() {
            _searchScope = scope;
          });
        },
      ),
    );
  }

  Widget _buildHistoryView() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // 书架搜索结果（对应原项目 rvBookshelfSearch Line 379-388）
        if (_bookshelfResults.isNotEmpty) ...[
          const Text(
            '书架',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _bookshelfResults.map((book) {
              return ActionChip(
                label: Text('${book.name} - ${book.author}'),
                onPressed: () {
                  // 点击书架中的书籍，跳转到书籍详情（对应原项目 showBookInfo Line 481-483）
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => BookInfoActivity(
                        bookUrl: book.bookUrl,
                        name: book.name,
                        author: book.author,
                      ),
                    ),
                  );
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
        ],

        // 搜索历史标题
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              '搜索历史',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            TextButton(onPressed: _clearHistory, child: const Text('清除')),
          ],
        ),

        const SizedBox(height: 8),

        // 历史记录列表
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _searchHistory.map((keyword) {
            return ActionChip(
              label: Text(keyword),
              onPressed: () {
                _searchController.text = keyword;
                _performSearch(keyword);
              },
            );
          }).toList(),
        ),

        if (_searchHistory.isEmpty)
          Padding(
            padding: const EdgeInsets.all(32),
            child: Center(
              child: Text(
                '暂无搜索历史',
                style: TextStyle(
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: 0.5),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildSearchResults() {
    if (_searchResults.isEmpty && !_isSearching) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.search_off,
              size: 80,
              color: Theme.of(
                context,
              ).colorScheme.primary.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 16),
            Text(
              '未找到相关书籍',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: Theme.of(
                  context,
                ).colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      itemCount: _searchResults.length,
      itemBuilder: (context, index) {
        final book = _searchResults[index];
        return _buildSearchResultItem(book);
      },
    );
  }

  Widget _buildSearchResultItem(SearchBook book) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: InkWell(
        onTap: () {
          // 点击搜索结果项，显示操作选项（对应原项目 SearchAdapter Line 75-77）
          _showBookOptions(book);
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

              // 信息
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 书名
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
                        // 书源数量徽章（对应原项目 SearchAdapter 中的源数量显示）
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Theme.of(
                              context,
                            ).colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${_sourceCountMap['${book.name}-${book.author}'] ?? 1}个书源',
                            style: TextStyle(
                              fontSize: 10,
                              color: Theme.of(
                                context,
                              ).colorScheme.onPrimaryContainer,
                            ),
                          ),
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

                    // 分类
                    if (book.kind != null && book.kind!.isNotEmpty)
                      Container(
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
                          book.kind!,
                          style: TextStyle(
                            fontSize: 11,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSecondaryContainer,
                          ),
                        ),
                      ),

                    const SizedBox(height: 4),

                    // 最新章节
                    if (book.latestChapterTitle != null)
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

                    // 简介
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

  void _showBookOptions(SearchBook book) {
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.add),
              title: const Text('加入书架'),
              onTap: () {
                Navigator.pop(context);
                // 添加到书架（对应原项目 BookInfoViewModel.addToBookshelf）
                _addToBookshelf(book);
              },
            ),
            ListTile(
              leading: const Icon(Icons.info),
              title: const Text('查看详情'),
              onTap: () {
                Navigator.pop(context);
                // 跳转到书籍详情页（对应原项目 SearchAdapter Line 75-77）
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => BookInfoActivity(
                      bookUrl: book.bookUrl,
                      name: book.name,
                      author: book.author,
                    ),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.swap_horiz),
              title: const Text('换源'),
              onTap: () {
                Navigator.pop(context);
                // 换源（对应原项目 ChangeBookSourceDialog）
                _changeSource(book);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addToBookshelf(SearchBook searchBook) async {
    try {
      // 1. 将 SearchBook 转换为 Book（对应原项目 SearchBook.toBook()）
      final book = searchBook.toBook();

      // 2. 移除“不在书架”标记（对应原项目 Book.removeType([BookType.notShelf])）
      book.removeType([BookType.notShelf]);

      // 3. 检查是否已在书架中
      final existingBook = await appDb.bookDao.getBookByNameAuthor(
        book.name,
        book.author,
      );

      if (existingBook != null) {
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('《${book.name}》已在书架中')));
        return;
      }

      // 4. 设置排序（对应原项目 Line 414-417）
      if (book.order == 0) {
        final minOrder = await appDb.bookDao.minOrder;
        book.order = minOrder - 1;
      }

      // 5. 保存到数据库（对应原项目 book.save()）
      await appDb.bookDao.insertBook(book: book);

      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('《${book.name}》已添加到书架')));
    } catch (e) {
      debugPrint('添加到书架失败: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('添加失败: $e')));
    }
  }

  /// 换源（对应原项目 ChangeBookSourceDialog）
  void _changeSource(SearchBook searchBook) {
    // 将 SearchBook 转换为 Book
    final book = searchBook.toBook();

    // 显示换源对话框
    showDialog(
      context: context,
      builder: (context) => ChangeSourceDialog(currentBook: book),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }
}
