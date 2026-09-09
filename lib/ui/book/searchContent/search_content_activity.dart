import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava_flutter/constants/event_bus.dart' as event_bus;
import 'package:legava_flutter/data/entities/book.dart';
import 'package:legava_flutter/data/entities/book_chapter.dart';
import 'package:legava_flutter/ui/widget/popup_action.dart';
import 'package:legava_flutter/utils/app_i18n.dart';
import 'package:legava_flutter/utils/event_bus_extensions.dart';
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
  final _scrollController = ScrollController();

  /// SAVE_CONTENT 事件订阅（对应原项目 SearchContentActivity.observeLiveBus）
  StreamSubscription? _saveContentSub;

  @override
  void initState() {
    super.initState();

    // 初始化
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref
          .read(searchContentViewModelProvider.notifier)
          .initBook(widget.bookUrl);
    });

    // 监听 SAVE_CONTENT 事件（对应原项目 observeLiveBus: observeEvent<Pair<Book, BookChapter>>(EventBus.SAVE_CONTENT)）
    // 当章节内容保存后，更新缓存章节名并刷新对应项
    _saveContentSub = eventBus.listen(
      event_bus.EventBus.saveContent,
      (data) {
        // 事件数据格式：{'book': Book, 'chapter': BookChapter}
        if (data is! Map) return;
        final eventBook = data['book'];
        final chapter = data['chapter'];
        if (eventBook is! Book || chapter is! BookChapter) return;

        // 检查是否是当前书籍（对应原项目 viewModel.book?.bookUrl?.let { bookUrl -> if (book.bookUrl == bookUrl) ... }）
        final currentBook = ref.read(searchContentViewModelProvider).book;
        if (currentBook == null || eventBook.bookUrl != currentBook.bookUrl) {
          return;
        }

        // 添加缓存文件名并刷新（对应原项目 viewModel.cacheChapterNames.add(chapter.getFileName()); adapter.notifyItemChanged(chapter.index, true)）
        ref
            .read(searchContentViewModelProvider.notifier)
            .addCacheFileName(chapter.getFileName());
      },
    );
  }

  @override
  void dispose() {
    _saveContentSub?.cancel();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // outer 仅订阅低/中频字段：replaceEnabled（AppBar）、isLoading（搜索框停止按钮）
    // 高频字段 searchedChapters（每章更新）通过 Consumer 隔离到进度区域，避免整页重建
    final replaceEnabled = ref.watch(
      searchContentViewModelProvider.select((s) => s.replaceEnabled),
    );
    final isLoading = ref.watch(
      searchContentViewModelProvider.select((s) => s.isLoading),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text('search_content'.getString(context)),
        actions: [
          // 替换开关菜单项（对应原项目 content_search.xml menu_enable_replace，checkable）
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'enable_replace') {
                ref
                    .read(searchContentViewModelProvider.notifier)
                    .toggleReplaceEnabled();
              }
            },
            itemBuilder: (context) => [
              AccentCheckedPopupMenuItem<String>(
                value: 'enable_replace',
                checked: replaceEnabled,
                label: 'replace'.getString(context),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // 搜索框
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'input_search_keyword'.getString(context),
                prefixIcon: const Icon(Icons.search),
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // 搜索中显示停止按钮（对应原项目 fbStop）
                    if (isLoading)
                      IconButton(
                        icon: const Icon(Icons.stop_circle),
                        tooltip: 'stop_search'.getString(context),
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

          // 搜索进度和结果统计（对应原项目 tvCurrentSearchInfo）
          // Consumer 隔离高频字段 searchedChapters，避免每章更新触发整页重建
          Consumer(builder: (context, ref, _) {
            final progress = ref.watch(searchContentViewModelProvider.select((s) => (
                  s.isLoading,
                  s.searchCancelled,
                  s.searchedChapters,
                  s.totalChapters,
                  s.searchResultCounts,
                )));
            final pIsLoading = progress.$1;
            final searchCancelled = progress.$2;
            final searchedChapters = progress.$3;
            final totalChapters = progress.$4;
            final searchResultCounts = progress.$5;

            if (!pIsLoading && searchResultCounts == 0 && !searchCancelled) {
              return const SizedBox.shrink();
            }
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  if (pIsLoading)
                    Expanded(
                      child: Text(
                        AppI18n.tFormat('searching_chapters_arg', [searchedChapters, totalChapters]),
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                  if (searchCancelled)
                    Expanded(
                      child: Text(
                        'search_cancelled'.getString(context),
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: Colors.orange,
                        ),
                      ),
                    ),
                  if (!pIsLoading && !searchCancelled && searchResultCounts > 0)
                    Expanded(
                      child: Text(
                        AppI18n.tFormat('found_result_count_arg', [searchResultCounts]),
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                  if (pIsLoading && totalChapters > 0)
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                ],
              ),
            );
          }),

          const SizedBox(height: 8),

          // 搜索结果列表
          // Consumer 隔离结果列表，避免进度高频更新触发列表重建
          Expanded(
            child: Consumer(builder: (context, ref, _) {
              final results = ref.watch(searchContentViewModelProvider.select((s) => (
                    s.searchResults,
                    s.isLoading,
                    s.error,
                    s.searchCancelled,
                    s.durChapterIndex,
                  )));
              final searchResults = results.$1;
              final rIsLoading = results.$2;
              final error = results.$3;
              final searchCancelled = results.$4;
              final durChapterIndex = results.$5;

              if (rIsLoading && searchResults.isEmpty) {
                return const Center(child: CircularProgressIndicator());
              }
              if (error != null) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(AppI18n.tFormat('error_arg', [error])),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: () {
                          ref
                              .read(searchContentViewModelProvider.notifier)
                              .initBook(widget.bookUrl);
                        },
                        child: Text('retry'.getString(context)),
                      ),
                    ],
                  ),
                );
              }
              if (searchResults.isEmpty) {
                return Center(
                  child: Text(
                    searchCancelled ? 'search_cancelled'.getString(context) : 'no_search_results'.getString(context),
                  ),
                );
              }
              return ListView.builder(
                controller: _scrollController,
                itemCount: searchResults.length,
                itemBuilder: (context, index) {
                  final result = searchResults[index];
                  return _buildSearchResultItem(
                    result,
                    durChapterIndex,
                  );
                },
              );
            }),
          ),

          // 底部操作栏（对应原项目 llSearchBaseInfo：tvCurrentSearchInfo + ivTop + ivBottom）
          Container(
            height: 36,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.1),
                  offset: const Offset(0, -1),
                  blurRadius: 3,
                ),
              ],
            ),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              children: [
                // 搜索信息文字（对应原项目 tvCurrentSearchInfo）
                Consumer(builder: (context, ref, _) {
                  final searchResultCounts = ref.watch(
                    searchContentViewModelProvider.select((s) => s.searchResultCounts),
                  );
                  return Expanded(
                    child: Text(
                      AppI18n.tFormat('search_result_count_arg', [searchResultCounts]),
                      style: const TextStyle(fontSize: 12),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                }),
                const SizedBox(width: 20),
                // 跳到顶部按钮（对应原项目 ivSearchContentTop）
                SizedBox(
                  width: 36,
                  height: 36,
                  child: IconButton(
                    icon: const Icon(Icons.arrow_drop_up),
                    tooltip: 'jump_to_top'.getString(context),
                    padding: EdgeInsets.zero,
                    onPressed: () {
                      if (_scrollController.hasClients) {
                        _scrollController.animateTo(
                          0,
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeOut,
                        );
                      }
                    },
                  ),
                ),
                // 跳到底部按钮（对应原项目 ivSearchContentBottom）
                SizedBox(
                  width: 36,
                  height: 36,
                  child: IconButton(
                    icon: const Icon(Icons.arrow_drop_down),
                    tooltip: 'jump_to_bottom'.getString(context),
                    padding: EdgeInsets.zero,
                    onPressed: () {
                      if (_scrollController.hasClients) {
                        final maxScroll = _scrollController.position.maxScrollExtent;
                        _scrollController.animateTo(
                          maxScroll,
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeOut,
                        );
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 构建搜索结果项
  ///
  /// [durChapterIndex] 当前阅读章节索引（对应原项目 SearchContentAdapter.Callback.durChapterIndex()）
  /// 当搜索结果的 chapterIndex 与 durChapterIndex 相同时，使用粗体高亮显示
  Widget _buildSearchResultItem(SearchResult result, int durChapterIndex) {
    // 对应原项目 SearchContentAdapter.convert: val isDur = callback.durChapterIndex() == item.chapterIndex
    final isDur = durChapterIndex == result.chapterIndex;

    return ListTile(
      title: Text(
        result.chapterTitle,
        style: TextStyle(
          fontWeight: isDur ? FontWeight.bold : FontWeight.normal,
        ),
      ),
      subtitle: Text(
        result.resultText,
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        // 对应原项目 tvSearchResult.paint.isFakeBoldText = isDur
        style: TextStyle(
          fontWeight: isDur ? FontWeight.bold : FontWeight.normal,
        ),
      ),
      onTap: () {
        // 跳转到对应章节和位置（对应原项目 SearchContentActivity.openSearchResult Line 241-252）
        // 返回 SearchResult 给调用者（通常是阅读器）
        Navigator.pop(context, result);
      },
    );
  }
}
