import 'package:flutter/material.dart';
import 'package:legado_flutter/data/entities/search_book.dart';

/// 书籍搜索界面 - 对应原 Android 项目的 SearchActivity
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  List<SearchBook> _searchResults = [];
  List<String> _searchHistory = [];
  bool _isSearching = false;
  bool _showHistory = true;

  @override
  void initState() {
    super.initState();
    _loadSearchHistory();
  }

  Future<void> _loadSearchHistory() async {
    // TODO: 从数据库加载搜索历史
    setState(() {
      _searchHistory = ['斗罗大陆', '完美世界', '凡人修仙传'];
    });
  }

  Future<void> _performSearch(String keyword) async {
    if (keyword.isEmpty) return;

    setState(() {
      _isSearching = true;
      _showHistory = false;
    });

    // TODO: 实现多书源并发搜索
    await Future.delayed(const Duration(seconds: 2));

    // 模拟搜索结果
    final results = List.generate(
      10,
      (index) => SearchBook(
        name: '$keyword ${index + 1}',
        author: '作者${index + 1}',
        kind: '玄幻',
        coverUrl: null,
        intro: '这是一本关于$keyword的精彩小说...',
        origin: '书源${index % 3 + 1}',
        originName: '书源${index % 3 + 1}',
        bookUrl: 'book_url_$index',
      ),
    );

    if (mounted) {
      setState(() {
        _searchResults = results;
        _isSearching = false;
      });

      // TODO: 保存搜索历史
      _saveSearchHistory(keyword);
    }
  }

  Future<void> _saveSearchHistory(String keyword) async {
    // TODO: 保存到数据库
    if (!_searchHistory.contains(keyword)) {
      setState(() {
        _searchHistory.insert(0, keyword);
        if (_searchHistory.length > 20) {
          _searchHistory = _searchHistory.take(20).toList();
        }
      });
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
            onPressed: () {
              setState(() {
                _searchHistory.clear();
              });
              Navigator.pop(context);
              // TODO: 从数据库删除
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
                });
              },
            ),
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () {
              _performSearch(_searchController.text);
            },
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

  Widget _buildHistoryView() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // 书架搜索提示
        Card(
          child: ListTile(
            leading: const Icon(Icons.book),
            title: const Text('书架搜索'),
            subtitle: const Text('在已添加的书籍中搜索'),
            onTap: () {
              // TODO: 搜索书架
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(const SnackBar(content: Text('书架搜索功能开发中')));
            },
          ),
        ),

        const SizedBox(height: 16),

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
          // TODO: 显示书籍详情或添加到书架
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
                        // 书源数量徽章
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
                            '1个书源',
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
                // TODO: 添加到书架
                _addToBookshelf(book);
              },
            ),
            ListTile(
              leading: const Icon(Icons.info),
              title: const Text('查看详情'),
              onTap: () {
                Navigator.pop(context);
                // TODO: 查看详情
              },
            ),
            ListTile(
              leading: const Icon(Icons.swap_horiz),
              title: const Text('换源'),
              onTap: () {
                Navigator.pop(context);
                // TODO: 换源
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addToBookshelf(SearchBook book) async {
    // TODO: 实现添加到书架功能
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('正在添加《${book.name}》到书架...')));

    await Future.delayed(const Duration(seconds: 1));

    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('添加成功')));
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }
}
