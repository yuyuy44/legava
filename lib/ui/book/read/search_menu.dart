import 'dart:async';
import 'package:flutter/material.dart';
import 'package:legava/ui/widget/empty_view.dart'; // EmptyView（统一空态）
import 'package:flutter_localization/flutter_localization.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/helpers/book/book_help.dart'; // BookHelp
import 'package:legava/helpers/book/content_processor.dart'; // ContentProcessor
import 'package:legava/ui/book/searchContent/search_result.dart'; // SearchResult

/// 搜索菜单 - 对应原 Android 项目的 SearchMenu.kt
///
/// 提供全文搜索功能，包括：搜索框、搜索结果列表、跳转到指定位置等
class SearchMenu extends StatefulWidget {
  final String bookUrl;
  final Function(SearchResult)? onSearchResultTap; // 点击搜索结果的回调

  const SearchMenu({super.key, required this.bookUrl, this.onSearchResultTap});

  @override
  State<SearchMenu> createState() => _SearchMenuState();
}

class _SearchMenuState extends State<SearchMenu> {
  final TextEditingController _searchController = TextEditingController();
  List<SearchResult> _searchResults = [];
  bool _isSearching = false;
  Book? _book;

  @override
  void initState() {
    super.initState();
    unawaited(_loadBook());
  }

  /// 加载书籍信息
  Future<void> _loadBook() async {
    try {
      final book = await appDb.bookDao.getBook(widget.bookUrl);
      if (mounted) {
        setState(() {
          _book = book;
        });
      }
    } catch (e) {
      debugPrint('加载书籍失败: $e');
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// 执行全文搜索（对应原项目 SearchContentViewModel.searchContent）
  Future<void> _performSearch() async {
    final query = _searchController.text.trim();
    if (query.isEmpty || _book == null) return;

    setState(() => _isSearching = true);

    try {
      // 1. 获取所有章节
      final chapters = await appDb.bookChapterDao.getChapterList(
        _book!.bookUrl,
      );

      final allResults = <SearchResult>[];

      // 2. 遍历所有章节进行搜索
      for (final chapter in chapters) {
        final chapterResults = await _searchChapter(query, chapter);
        allResults.addAll(chapterResults);
      }

      if (mounted) {
        setState(() {
          _searchResults = allResults;
          _isSearching = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSearching = false;
        });
      }
      debugPrint('搜索失败: $e');
    }
  }

  /// 搜索单个章节（对应原项目 SearchContentViewModel.searchChapter）
  Future<List<SearchResult>> _searchChapter(
    String query,
    BookChapter chapter,
  ) async {
    if (_book == null) return [];

    try {
      // 1. 获取章节内容（对应原项目 BookHelp.getContent）
      final chapterContent = await BookHelp.getContent(_book!, chapter);
      if (chapterContent == null || chapterContent.isEmpty) {
        return [];
      }

      // 2. 应用内容处理器（对应原项目 ContentProcessor.getContent）
      final processor = await ContentProcessor.getAsync(_book!);
      final bookContent = await processor.getContent(
        _book!,
        chapter,
        chapterContent,
        includeTitle: false,
      );

      // 3. 将 BookContent 的 textList 列表转换为字符串
      final content = bookContent.textList.join('\n');

      // 4. 搜索关键词在内容中的位置
      final positions = _searchPosition(content, query);
      if (positions.isEmpty) {
        return [];
      }

      // 5. 构建搜索结果
      final results = <SearchResult>[];
      for (final queryIndexInChapter in positions) {
        final (queryIndexInResult, resultText) = _getResultAndQueryIndex(
          content,
          queryIndexInChapter,
          query,
        );

        results.add(
          SearchResult(
            resultCountWithinChapter: positions.length,
            resultText: resultText,
            chapterTitle: chapter.title,
            query: query,
            chapterIndex: chapter.index,
            queryIndexInResult: queryIndexInResult,
            queryIndexInChapter: queryIndexInChapter,
          ),
        );
      }

      return results;
    } catch (e) {
      debugPrint('搜索章节失败: ${chapter.title} - $e');
      return [];
    }
  }

  /// 搜索位置（对应原项目 SearchContentViewModel.searchPosition Line 95-103）
  List<int> _searchPosition(String content, String pattern) {
    final positions = <int>[];
    var index = content.indexOf(pattern);
    while (index >= 0) {
      positions.add(index);
      index = content.indexOf(pattern, index + pattern.length);
    }
    return positions;
  }

  /// 获取结果和查询索引（对应原项目 SearchContentViewModel.getResultAndQueryIndex Line 106-123）
  (int, String) _getResultAndQueryIndex(
    String content,
    int queryIndexInContent,
    String query,
  ) {
    // 左右移动20个字符，构建关键词周边文字
    const length = 20;
    var po1 = queryIndexInContent - length;
    var po2 = queryIndexInContent + query.length + length;

    if (po1 < 0) po1 = 0;
    if (po2 > content.length) po2 = content.length;

    final queryIndexInResult = queryIndexInContent - po1;
    final newText = content.substring(po1, po2);

    return (queryIndexInResult, newText);
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Theme.of(context).colorScheme.surface,
      child: Column(
        children: [
          // 搜索框
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'search_full_text_hint'.getString(context),
                      prefixIcon: const Icon(Icons.search),
                      border: const OutlineInputBorder(),
                    ),
                    onSubmitted: (_) => _performSearch(),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: _isSearching ? null : _performSearch,
                  child: Text('action_search'.getString(context)),
                ),
              ],
            ),
          ),

          // 搜索结果列表
          Expanded(
            child: _isSearching
                ? const Center(child: CircularProgressIndicator())
                : _searchResults.isEmpty
                ? EmptyView(text: 'no_search_results'.getString(context))
                : ListView.builder(
                    itemCount: _searchResults.length,
                    itemBuilder: (context, index) {
                      final result = _searchResults[index];
                      return ListTile(
                        title: Text(result.chapterTitle),
                        subtitle: Text(result.resultText),
                        onTap: () {
                          // 跳转到指定章节和位置（对应原项目 SearchMenu.kt Line 151-154）
                          widget.onSearchResultTap?.call(result);
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
