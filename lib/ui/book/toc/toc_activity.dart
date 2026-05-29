import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/data/entities/book_chapter.dart';
import 'package:legado_flutter/data/entities/bookmark.dart';
import 'toc_view_model.dart';
import 'bookmark_fragment.dart';
import 'toc_activity_result.dart';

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
  TextEditingController? _searchController;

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
    _searchController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tocState = ref.watch(tocViewModelProvider);
    final notifier = ref.read(tocViewModelProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: Text(tocState.book?.name ?? '目录'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: '章节'),
            Tab(text: '书签'),
          ],
          onTap: (index) {
            // 切换标签时清空搜索
            if (_searchController != null &&
                _searchController!.text.isNotEmpty) {
              _searchController!.clear();
              notifier.clearSearch();
            }
          },
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () {
              _showSearchDialog(notifier);
            },
            tooltip: '搜索',
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              switch (value) {
                case 'reverse':
                  notifier.reverseToc();
                  break;
                case 'export_bookmark':
                  notifier.exportBookmarks(context, false); // 导出为文本
                  break;
                case 'export_md':
                  notifier.exportBookmarks(context, true); // 导出为 Markdown
                  break;
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'reverse',
                child: Row(
                  children: [
                    Icon(Icons.swap_vert),
                    SizedBox(width: 8),
                    Text('倒序'),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'export_bookmark',
                child: Row(
                  children: [
                    Icon(Icons.file_download),
                    SizedBox(width: 8),
                    Text('导出书签'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'export_md',
                child: Row(
                  children: [
                    Icon(Icons.description),
                    SizedBox(width: 8),
                    Text('导出为Markdown'),
                  ],
                ),
              ),
            ],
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
                ChapterListTab(
                  chapters: tocState.chapterList,
                  currentChapterIndex: tocState.currentChapterIndex,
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

  /// 显示搜索对话框
  void _showSearchDialog(TocNotifier notifier) {
    _searchController ??= TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('搜索'),
        content: TextField(
          controller: _searchController,
          decoration: const InputDecoration(
            hintText: '输入搜索关键词',
            prefixIcon: Icon(Icons.search),
          ),
          onChanged: (value) {
            final tabIndex = _tabController.index;
            if (tabIndex == 0) {
              notifier.searchChapters(value);
            } else {
              notifier.searchBookmarks(value);
            }
          },
        ),
        actions: [
          TextButton(
            onPressed: () {
              _searchController?.clear();
              notifier.clearSearch();
              Navigator.pop(context);
            },
            child: const Text('取消'),
          ),
        ],
      ),
    );
  }

  /// 显示书签编辑对话框
  void _showBookmarkDialog(Bookmark bookmark, TocNotifier notifier) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('书签操作'),
        content: Text(
          '章节: ${bookmark.chapterName}\n位置: ${bookmark.chapterPos}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () async {
              final navigator = Navigator.of(context);
              await notifier.deleteBookmark(bookmark.time);
              if (!context.mounted) return;
              navigator.pop();
            },
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('删除'),
          ),
        ],
      ),
    );
  }
}

/// 章节列表标签页 - 对应 ChapterListFragment
class ChapterListTab extends StatefulWidget {
  final List<BookChapter> chapters;
  final int? currentChapterIndex;
  final Function(BookChapter) onChapterTap;

  const ChapterListTab({
    super.key,
    required this.chapters,
    required this.currentChapterIndex,
    required this.onChapterTap,
  });

  @override
  State<ChapterListTab> createState() => _ChapterListTabState();
}

class _ChapterListTabState extends State<ChapterListTab> {
  final _scrollController = ScrollController();
  bool _hasScrolledToCurrent = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToCurrentChapter());
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToCurrentChapter() {
    if (_hasScrolledToCurrent || widget.currentChapterIndex == null) return;
    _hasScrolledToCurrent = true;
    final index = widget.currentChapterIndex!;
    if (index < widget.chapters.length && _scrollController.hasClients) {
      _scrollController.jumpTo(index * 48.0);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.chapters.isEmpty) {
      return const Center(child: Text('暂无章节'));
    }

    final primaryColor = Theme.of(context).colorScheme.primary;
    final bodyMedium = Theme.of(context).textTheme.bodyMedium;

    return ListView.builder(
      controller: _scrollController,
      itemCount: widget.chapters.length,
      itemExtent: 48.0,
      addAutomaticKeepAlives: false,
      addRepaintBoundaries: false,
      itemBuilder: (context, index) {
        final chapter = widget.chapters[index];
        final isCurrent = index == widget.currentChapterIndex;

        return InkWell(
          onTap: () => widget.onChapterTap(chapter),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Row(
                children: [
                  if (isCurrent)
                    Padding(
                      padding: const EdgeInsets.only(right: 8.0),
                      child: Icon(Icons.play_circle_fill,
                          size: 18, color: primaryColor),
                    ),
                  Expanded(
                    child: Text(
                      chapter.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: isCurrent
                          ? bodyMedium?.copyWith(
                              color: primaryColor,
                              fontWeight: FontWeight.bold,
                            )
                          : bodyMedium,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
