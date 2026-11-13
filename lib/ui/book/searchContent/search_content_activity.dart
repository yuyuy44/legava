import 'package:material_ui/material_ui.dart';
import 'package:legava/ui/widget/empty_view.dart'; // EmptyView（统一空态）
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/constants/event_bus.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/ui/widget/popup_action.dart';
import 'package:legava/utils/app_i18n.dart';

import 'search_content_view_model.dart';
import 'content_search_anchor.dart';
import 'content_search_scope.dart';
import 'search_content_adapter.dart'; // SearchContentItem

import 'dart:async';

/// 全文搜索界面 - 对应原 Android 项目的 SearchContentActivity
class SearchContentScreen extends ConsumerStatefulWidget {
  final String bookUrl;

  /// 打开搜索页时的阅读位置锚点（对应上游 searchAnchorKey）
  ///
  /// 仅「向下 / 向上」搜索使用；为空时退化为只按章节裁剪（旧行为）。
  final ContentSearchAnchor? anchor;

  const SearchContentScreen({super.key, required this.bookUrl, this.anchor});

  @override
  ConsumerState<SearchContentScreen> createState() =>
      _SearchContentScreenState();
}

class _SearchContentScreenState extends ConsumerState<SearchContentScreen> {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();

  /// SAVE_CONTENT 事件订阅（对应原项目 SearchContentActivity.observeLiveBus）
  void Function()? _saveContentSub;

  @override
  void initState() {
    super.initState();

    // 初始化
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(
        ref
            .read(searchContentProvider(widget.bookUrl).notifier)
            .initBook(anchor: widget.anchor),
      );
    });

    // 监听 SAVE_CONTENT 事件（对应原项目 observeLiveBus: observeEvent<Pair<Book, BookChapter>>(EventBus.SAVE_CONTENT)）
    // 当章节内容保存后，更新缓存章节名并刷新对应项
    _saveContentSub = observeEvent(EventBus.saveContent, (data) {
      // 事件数据格式：{'book': Book, 'chapter': BookChapter}
      if (data is! Map) return;
      final eventBook = data['book'];
      final chapter = data['chapter'];
      if (eventBook is! Book || chapter is! BookChapter) return;

      // 检查是否是当前书籍（对应原项目 viewModel.book?.bookUrl?.let { bookUrl -> if (book.bookUrl == bookUrl) ... }）
      final currentBook = ref.read(searchContentProvider(widget.bookUrl)).book;
      if (currentBook == null || eventBook.bookUrl != currentBook.bookUrl) {
        return;
      }

      // 添加缓存文件名并刷新（对应原项目 viewModel.cacheChapterNames.add(chapter.getFileName()); adapter.notifyItemChanged(chapter.index, true)）
      ref
          .read(searchContentProvider(widget.bookUrl).notifier)
          .addCacheFileName(chapter.getFileName());
    });
  }

  @override
  void dispose() {
    _saveContentSub?.call();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // outer 仅订阅低/中频字段：replaceEnabled（AppBar）、isLoading（搜索框停止按钮）
    // 高频字段 searchedChapters（每章更新）通过 Consumer 隔离到进度区域，避免整页重建
    final replaceEnabled = ref.watch(
      searchContentProvider(widget.bookUrl).select((s) => s.replaceEnabled),
    );
    final isLoading = ref.watch(
      searchContentProvider(widget.bookUrl).select((s) => s.isLoading),
    );
    // 搜索选项（范围/替换/正则）都要显示勾选状态
    final scope = ref.watch(
      searchContentProvider(widget.bookUrl).select((s) => s.scope),
    );
    final regexEnabled = ref.watch(
      searchContentProvider(widget.bookUrl).select((s) => s.regexEnabled),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text('search_content'.getString(context)),
        actions: [
          // 搜索选项菜单（对应原项目 content_search.xml）
          PopupMenuButton<String>(
            onSelected: (value) {
              final notifier = ref.read(
                searchContentProvider(widget.bookUrl).notifier,
              );
              switch (value) {
                case 'enable_replace':
                  notifier.toggleReplaceEnabled();
                  break;
                case 'enable_regex':
                  notifier.toggleRegexEnabled();
                  break;
                case 'scope_all':
                  notifier.setScope(ContentSearchScope.all);
                  break;
                case 'scope_down':
                  notifier.setScope(ContentSearchScope.down);
                  break;
                case 'scope_up':
                  notifier.setScope(ContentSearchScope.up);
                  break;
              }
            },
            itemBuilder: (context) => [
              AccentCheckedPopupMenuItem<String>(
                value: 'scope_all',
                checked: scope == ContentSearchScope.all,
                label: 'content_search_scope_all'.getString(context),
              ),
              AccentCheckedPopupMenuItem<String>(
                value: 'scope_down',
                checked: scope == ContentSearchScope.down,
                label: 'content_search_scope_down'.getString(context),
              ),
              AccentCheckedPopupMenuItem<String>(
                value: 'scope_up',
                checked: scope == ContentSearchScope.up,
                label: 'content_search_scope_up'.getString(context),
              ),
              AccentCheckedPopupMenuItem<String>(
                value: 'enable_replace',
                checked: replaceEnabled,
                label: 'replace'.getString(context),
              ),
              AccentCheckedPopupMenuItem<String>(
                value: 'enable_regex',
                checked: regexEnabled,
                label: 'content_search_regex'.getString(context),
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
                              .read(
                                searchContentProvider(widget.bookUrl).notifier,
                              )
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
                  unawaited(
                    ref
                        .read(searchContentProvider(widget.bookUrl).notifier)
                        .searchContent(value),
                  );
                }
              },
            ),
          ),

          // 搜索进度和结果统计（对应原项目 tvCurrentSearchInfo）
          // Consumer 隔离高频字段 searchedChapters，避免每章更新触发整页重建
          Consumer(
            builder: (context, ref, _) {
              final progress = ref.watch(
                searchContentProvider(widget.bookUrl).select(
                  (s) => (
                    s.isLoading,
                    s.searchCancelled,
                    s.searchedChapters,
                    s.totalChapters,
                    s.searchResultCounts,
                  ),
                ),
              );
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
                          AppI18n.tFormat('searching_chapters_arg', [
                            searchedChapters,
                            totalChapters,
                          ]),
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                    if (searchCancelled)
                      Expanded(
                        child: Text(
                          'search_cancelled'.getString(context),
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(color: Colors.orange),
                        ),
                      ),
                    if (!pIsLoading &&
                        !searchCancelled &&
                        searchResultCounts > 0)
                      Expanded(
                        child: Text(
                          AppI18n.tFormat('found_result_count_arg', [
                            searchResultCounts,
                          ]),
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
            },
          ),

          const SizedBox(height: 8),

          // 搜索结果列表
          // Consumer 隔离结果列表，避免进度高频更新触发列表重建
          Expanded(
            child: Consumer(
              builder: (context, ref, _) {
                final results = ref.watch(
                  searchContentProvider(widget.bookUrl).select(
                    (s) => (
                      s.searchResults,
                      s.isLoading,
                      s.error,
                      s.searchCancelled,
                      s.durChapterIndex,
                    ),
                  ),
                );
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
                            unawaited(
                              ref
                                  .read(
                                    searchContentProvider(widget.bookUrl)
                                        .notifier,
                                  )
                                  .initBook(anchor: widget.anchor),
                            );
                          },
                          child: Text('retry'.getString(context)),
                        ),
                      ],
                    ),
                  );
                }
                if (searchResults.isEmpty) {
                  return EmptyView(
                    text: searchCancelled
                        ? 'search_cancelled'.getString(context)
                        : 'no_search_results'.getString(context),
                  );
                }
                return ListView.builder(
                  controller: _scrollController,
                  itemCount: searchResults.length,
                  itemBuilder: (context, index) {
                    final result = searchResults[index];
                    return SearchContentItem(
                      result: result,
                      isCurrentChapter: durChapterIndex == result.chapterIndex,
                      onTap: () => Navigator.pop(context, result),
                    );
                  },
                );
              },
            ),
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
                Consumer(
                  builder: (context, ref, _) {
                    final searchResultCounts = ref.watch(
                      searchContentProvider(widget.bookUrl)
                          .select((s) => s.searchResultCounts),
                    );
                    return Expanded(
                      child: Text(
                        AppI18n.tFormat('search_result_count_arg', [
                          searchResultCounts,
                        ]),
                        style: const TextStyle(fontSize: 12),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  },
                ),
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
                      // 对齐原项目 ivSearchContentTop:
                      // mLayoutManager.scrollToPositionWithOffset(0, 0) —— 瞬时
                      if (_scrollController.hasClients) {
                        _scrollController.jumpTo(0);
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
                      // 对齐原项目 ivSearchContentBottom:
                      // scrollToPositionWithOffset(itemCount - 1, 0) —— 瞬时
                      if (_scrollController.hasClients) {
                        _scrollController.jumpTo(
                          _scrollController.position.maxScrollExtent,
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
}
