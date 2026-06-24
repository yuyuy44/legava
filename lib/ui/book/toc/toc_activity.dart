import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/constants/event_bus.dart' as event_bus;
import 'package:legado_flutter/data/entities/book.dart';
import 'package:legado_flutter/data/entities/book_chapter.dart';
import 'package:legado_flutter/helpers/config/app_config.dart';
import 'package:legado_flutter/models/read_book.dart';
import 'package:legado_flutter/ui/about/app_log_dialog.dart';
import 'package:legado_flutter/ui/book/toc/rule/txt_toc_rule_dialog.dart';
import 'package:legado_flutter/utils/event_bus_extensions.dart';
import 'toc_view_model.dart';
import 'bookmark_fragment.dart';
import 'toc_activity_result.dart';
import 'chapter_list_adapter.dart';

/// 章节目录界面 - 对应原 Android 项目的 TocActivity
/// 包含两个标签页：章节列表（ChapterListFragment）和书签（BookmarkFragment）
class TocScreen extends ConsumerStatefulWidget {
  final String bookUrl;

  const TocScreen({super.key, required this.bookUrl});

  @override
  ConsumerState<TocScreen> createState() => _TocScreenState();
}

class _TocScreenState extends ConsumerState<TocScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  bool _isSearching = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);

    // 初始化 Notifier
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(tocViewModelProvider.notifier).loadBook(widget.bookUrl);
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tocState = ref.watch(tocViewModelProvider);
    final notifier = ref.read(tocViewModelProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        // 搜索框内嵌在 TitleBar（对应原项目 SearchView 内嵌 TitleBar）
        title: _isSearching
            ? TextField(
                controller: _searchController,
                decoration: const InputDecoration(
                  hintText: '搜索章节或书签',
                  border: InputBorder.none,
                  hintStyle: TextStyle(color: Colors.white70),
                ),
                style: const TextStyle(color: Colors.white),
                onChanged: (value) {
                  // 实时搜索（对应原项目 onQueryTextChange）
                  final tabIndex = _tabController.index;
                  if (tabIndex == 0) {
                    notifier.searchChapters(value);
                  } else {
                    notifier.searchBookmarks(value);
                  }
                },
              )
            : Text(tocState.book?.name ?? 'chapter_list'.getString(context)),
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(text: 'chapter_list'.getString(context)),
            Tab(text: 'bookmark'.getString(context)),
          ],
          onTap: (index) {
            // 切换标签时清空搜索
            if (_searchController.text.isNotEmpty) {
              _searchController.clear();
              notifier.clearSearch();
            }
          },
        ),
        actions: [
          // 搜索/关闭搜索按钮（对应原项目 SearchView 展开/收起）
          if (_isSearching)
            IconButton(
              icon: const Icon(Icons.close),
              onPressed: () {
                _searchController.clear();
                notifier.clearSearch();
                setState(() {
                  _isSearching = false;
                });
              },
            )
          else
            IconButton(
              icon: const Icon(Icons.search),
              onPressed: () {
                setState(() {
                  _isSearching = true;
                });
              },
              tooltip: 'search'.getString(context),
            ),
          PopupMenuButton<String>(
            onSelected: (value) {
              _onMenuSelected(value, notifier);
            },
            itemBuilder: (context) {
              final isBookmarkTab = _tabController.index == 1;
              final book = ref.read(tocViewModelProvider).book;
              final isLocalTxt = book?.isLocalTxt ?? false;

              return [
                // ===== menu_group_text（仅本地 TXT 书籍显示，对应原项目 menu_group_text）=====
                if (isLocalTxt && !isBookmarkTab) ...[
                  // 目录正则规则（对应原项目 menu_toc_regex）
                  PopupMenuItem(
                    value: 'toc_regex',
                    child: Row(
                      children: [
                        const Icon(Icons.rule),
                        const SizedBox(width: 8),
                        Text('txt_toc_rule'.getString(context)),
                      ],
                    ),
                  ),
                  // 分割长章节（对应原项目 menu_split_long_chapter，checkable）
                  PopupMenuItem(
                    value: 'split_long_chapter',
                    child: Row(
                      children: [
                        Icon(
                          (book?.getSplitLongChapter() ?? true)
                              ? Icons.check_box
                              : Icons.check_box_outline_blank,
                        ),
                        const SizedBox(width: 8),
                        Text('split_long_chapter'.getString(context)),
                      ],
                    ),
                  ),
                  const PopupMenuDivider(),
                ],

                // ===== menu_group_toc（章节列表标签页显示，对应原项目 menu_group_toc）=====
                if (!isBookmarkTab) ...[
                  // 反转目录（对应原项目 menu_reverse_toc）
                  PopupMenuItem(
                    value: 'reverse',
                    child: Row(
                      children: [
                        const Icon(Icons.swap_vert),
                        const SizedBox(width: 8),
                        Text('reverse_toc'.getString(context)),
                      ],
                    ),
                  ),
                  // 使用替换（对应原项目 menu_use_replace，checkable）
                  PopupMenuItem(
                    value: 'use_replace',
                    child: Row(
                      children: [
                        Icon(
                          AppConfig.instance.tocUiUseReplace
                              ? Icons.check_box
                              : Icons.check_box_outline_blank,
                        ),
                        const SizedBox(width: 8),
                        Text('use_replace'.getString(context)),
                      ],
                    ),
                  ),
                  // 加载字数（对应原项目 menu_load_word_count，checkable）
                  PopupMenuItem(
                    value: 'load_word_count',
                    child: Row(
                      children: [
                        Icon(
                          AppConfig.instance.tocCountWords
                              ? Icons.check_box
                              : Icons.check_box_outline_blank,
                        ),
                        const SizedBox(width: 8),
                        Text('load_word_count'.getString(context)),
                      ],
                    ),
                  ),
                ],

                // ===== menu_group_bookmark（书签标签页显示，对应原项目 menu_group_bookmark）=====
                if (isBookmarkTab) ...[
                  PopupMenuItem(
                    value: 'export_bookmark',
                    child: Row(
                      children: [
                        const Icon(Icons.file_download),
                        const SizedBox(width: 8),
                        Text('export'.getString(context)),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'export_md',
                    child: Row(
                      children: [
                        const Icon(Icons.description),
                        const SizedBox(width: 8),
                        Text('export_md'.getString(context)),
                      ],
                    ),
                  ),
                ],

                // ===== 日志（对应原项目 menu_log）=====
                const PopupMenuDivider(),
                PopupMenuItem(
                  value: 'log',
                  child: Row(
                    children: [
                      const Icon(Icons.article),
                      const SizedBox(width: 8),
                      Text('log'.getString(context)),
                    ],
                  ),
                ),
              ];
            },
          ),
        ],
      ),
      body: tocState.isLoading
          ? const Center(child: CircularProgressIndicator())
          : tocState.error != null
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('错误: ${tocState.error}'),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => notifier.loadBook(widget.bookUrl),
                    child: const Text('重试'),
                  ),
                ],
              ),
            )
          : TabBarView(
              controller: _tabController,
              children: [
                // 章节列表标签页
                _ChapterListTab(
                  onChapterTap: (chapter) {
                    // 跳转到章节并返回结果（对应原项目 ChapterListFragment.openChapter Line 174-183）
                    Navigator.pop(
                      context,
                      TocActivityResult(
                        index: chapter.index,
                        chapterPos: 0, // 从章节开头开始阅读
                        chapterChanged:
                            chapter.index !=
                            (tocState.currentChapterIndex ?? 0),
                      ),
                    );
                  },
                ),
                // 书签标签页 - 对应 BookmarkFragment
                BookmarkFragment(
                  durChapterIndex: tocState.currentChapterIndex ?? 0,
                ),
              ],
            ),
    );
  }

  /// 菜单选择处理（对应原项目 TocActivity.onCompatOptionsItemSelected Line 127-171）
  Future<void> _onMenuSelected(String value, TocNotifier notifier) async {
    switch (value) {
      // 目录正则规则（对应原项目 Line 129-131）
      case 'toc_regex':
        final book = ref.read(tocViewModelProvider).book;
        final result = await showDialog<String>(
          context: context,
          builder: (context) => TxtTocRuleDialog(tocRegex: book?.tocUrl),
        );
        if (result != null && book != null) {
          // 对应原项目 onTocRegexDialogResult
          book.tocUrl = result;
          await _upBookAndToc(book, notifier);
        }
        break;

      // 分割长章节（对应原项目 Line 133-139，checkable 切换）
      case 'split_long_chapter':
        final book = ref.read(tocViewModelProvider).book;
        if (book != null) {
          final newValue = !book.getSplitLongChapter();
          book.setSplitLongChapter(newValue);
          await _upBookAndToc(book, notifier);
        }
        break;

      // 倒序（对应原项目 Line 141-147）
      case 'reverse':
        // 对应原项目 viewModel.reverseToc { ... }
        // 回调中调用 chapterListCallBack?.upChapterList 和 setResult
        await notifier.reverseToc(
          success: (book) async {
            // 对应原项目 viewModel.chapterListCallBack?.upChapterList(searchView?.query?.toString())
            // Flutter 中通过 refreshChapterDisplay 刷新章节列表显示
            await notifier.refreshChapterDisplay();

            // 对应原项目 setResult(RESULT_OK, Intent().apply { putExtra("index", it.durChapterIndex) ... })
            if (mounted) {
              Navigator.pop(
                context,
                TocActivityResult(
                  index: book.durChapterIndex,
                  chapterPos: 0,
                  chapterChanged: true,
                ),
              );
            }
          },
        );
        break;

      // 使用替换规则（对应原项目 Line 149-153，checkable 切换）
      case 'use_replace':
        AppConfig.instance.tocUiUseReplace = !AppConfig.instance.tocUiUseReplace;
        // 刷新章节列表显示
        await notifier.refreshChapterDisplay();
        break;

      // 加载字数（对应原项目 Line 155-158，checkable 切换）
      case 'load_word_count':
        AppConfig.instance.tocCountWords = !AppConfig.instance.tocCountWords;
        // 刷新章节列表显示
        await notifier.refreshChapterDisplay();
        break;

      // 导出书签
      case 'export_bookmark':
        notifier.exportBookmarks(context, false);
        break;

      // 导出为 Markdown
      case 'export_md':
        notifier.exportBookmarks(context, true);
        break;

      // 日志（对应原项目 Line 168: showDialogFragment<AppLogDialog>()）
      case 'log':
        if (mounted) {
          showDialog(
            context: context,
            builder: (context) => const AppLogDialog(),
          );
        }
        break;
    }
  }

  /// 更新书籍和目录（对应原项目 TocActivity.upBookAndToc Line 180-192）
  ///
  /// 显示等待对话框，调用 upBookAndToc，完成后隐藏对话框并通知 ReadBook
  Future<void> _upBookAndToc(Book book, TocNotifier notifier) async {
    // 显示等待对话框（对应原项目 waitDialog.show()）
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const PopScope(
        canPop: false,
        child: Dialog(
          child: Padding(
            padding: EdgeInsets.all(20),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(width: 20),
                Text('正在更新目录...'),
              ],
            ),
          ),
        ),
      ),
    );

    try {
      // 调用 upBookAndToc（对应原项目 viewModel.upBookTocRule(book) { ... }）
      final error = await notifier.upBookAndToc(book);

      // 隐藏等待对话框（对应原项目 waitDialog.dismiss()）
      if (mounted) {
        Navigator.of(context).pop();

        // 通知 ReadBook（对应原项目 if (ReadBook.book == book) { ... }）
        final readBook = ReadBookNotifier.instance;
        if (readBook != null && readBook.book?.bookUrl == book.bookUrl) {
          if (error == null) {
            // 成功（对应原项目 ReadBook.upMsg(null)）
            readBook.upMsg(null);
          } else {
            // 失败（对应原项目 ReadBook.upMsg("LoadTocError:${it.localizedMessage}")）
            readBook.upMsg('LoadTocError:${error.toString()}');
          }
        }
      }
    } catch (e) {
      // 隐藏等待对话框
      if (mounted) {
        Navigator.of(context).pop();
      }
    }
  }

}

/// 章节列表标签页 - 对应 ChapterListFragment
/// 使用 ChapterListAdapter 显示章节列表项，包含缓存状态、VIP标记、字数、卷名
class _ChapterListTab extends ConsumerStatefulWidget {
  final Function(BookChapter) onChapterTap;

  const _ChapterListTab({
    required this.onChapterTap,
  });

  @override
  ConsumerState<_ChapterListTab> createState() => _ChapterListTabState();
}

class _ChapterListTabState extends ConsumerState<_ChapterListTab> {
  final _scrollController = ScrollController();
  bool _hasScrolledToCurrent = false;

  /// SAVE_CONTENT 事件订阅（对应原项目 ChapterListFragment.observeLiveBus）
  StreamSubscription? _saveContentSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToCurrentChapter());

    // 监听 SAVE_CONTENT 事件（对应原项目 ChapterListFragment.observeLiveBus L101-118）
    // 当章节内容保存后，更新 adapter.cacheFileNames 并刷新对应项
    _saveContentSub = eventBus.listen(
      event_bus.EventBus.saveContent,
      (data) {
        // 事件数据格式：{'book': Book, 'chapter': BookChapter}
        if (data is! Map) return;
        final eventBook = data['book'];
        final chapter = data['chapter'];
        if (eventBook is! Book || chapter is! BookChapter) return;

        // 检查是否是当前书籍（对应原项目 viewModel.bookData.value?.bookUrl?.let { bookUrl -> if (book.bookUrl == bookUrl) ... }）
        final currentBook = ref.read(tocViewModelProvider).book;
        if (currentBook == null || eventBook.bookUrl != currentBook.bookUrl) {
          return;
        }

        // 添加缓存文件名（对应原项目 adapter.cacheFileNames.add(chapter.getFileName())）
        ref.read(tocViewModelProvider.notifier).addCacheFileName(
          chapter.getFileName(),
        );
      },
    );
  }

  @override
  void dispose() {
    _saveContentSub?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToCurrentChapter() {
    if (_hasScrolledToCurrent) return;
    final tocState = ref.read(tocViewModelProvider);
    final index = tocState.currentChapterIndex;
    if (index != null && index < tocState.chapterList.length && _scrollController.hasClients) {
      _hasScrolledToCurrent = true;
      _scrollController.animateTo(
        index * 60.0, // 估算每项高度
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  /// 检查章节是否已缓存（对应原项目 ChapterListAdapter.upHasCache）
  bool _isChapterCached(BookChapter chapter, bool isLocalBook, Set<String> cacheFileNames) {
    // 本地书籍或卷名直接认为已缓存（对应原项目 callback.isLocalBook || item.isVolume || cacheFileNames.contains(...)）
    if (isLocalBook || chapter.isVolume) {
      return true;
    }
    return cacheFileNames.contains(chapter.getFileName());
  }

  @override
  Widget build(BuildContext context) {
    final tocState = ref.watch(tocViewModelProvider);
    final chapters = tocState.chapterList;
    final book = tocState.book;
    final isLocalBook = book?.isLocal ?? false;
    final cacheFileNames = tocState.cacheFileNames;
    final displayTitleMap = tocState.displayTitleMap;
    final currentChapterIndex = tocState.currentChapterIndex;

    if (chapters.isEmpty) {
      return Center(child: Text('chapter_list_empty'.getString(context)));
    }

    return ListView.builder(
      controller: _scrollController,
      itemCount: chapters.length,
      addAutomaticKeepAlives: false,
      addRepaintBoundaries: false,
      itemBuilder: (context, index) {
        final chapter = chapters[index];
        final isCurrent = chapter.index == currentChapterIndex;
        final hasCache = _isChapterCached(chapter, isLocalBook, cacheFileNames);
        // 获取显示标题（对应原项目 ChapterListAdapter.getDisplayTitle）
        final displayTitle = displayTitleMap[chapter.title] ?? chapter.title;

        return ChapterListAdapter(
          chapter: chapter,
          isCurrentChapter: isCurrent,
          hasCache: hasCache,
          displayTitle: displayTitle,
          onTap: () => widget.onChapterTap(chapter),
          onLongPress: () {
            // 显示章节标题（对应原项目 longToastOnUi）
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(displayTitle),
                duration: const Duration(seconds: 2),
              ),
            );
          },
        );
      },
    );
  }
}
