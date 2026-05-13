import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'toc_view_model.dart';
import 'chapter_list_adapter.dart';
import 'toc_activity_result.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/book.dart';
import 'package:legado_flutter/data/entities/book_chapter.dart';
import 'package:legado_flutter/helpers/book/book_help.dart';

/// 章节列表片段 - 对应原 Android 项目的 ChapterListFragment.kt
class ChapterListFragment extends ConsumerStatefulWidget {
  final int durChapterIndex;
  final int totalChapters;

  const ChapterListFragment({
    super.key,
    required this.durChapterIndex,
    required this.totalChapters,
  });

  @override
  ConsumerState<ChapterListFragment> createState() =>
      _ChapterListFragmentState();
}

class _ChapterListFragmentState extends ConsumerState<ChapterListFragment> {
  final _scrollController = ScrollController();
  Set<String> _cacheFileNames = {}; // 缓存的文件名集合

  @override
  void initState() {
    super.initState();
    // 初始加载章节列表和缓存状态
    _loadChapters();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  /// 加载章节列表（对应原项目 upChapterList Line 120-134）
  Future<void> _loadChapters() async {
    final state = ref.read(tocViewModelProvider);
    final book = state.book;
    if (book == null) return;

    try {
      // 获取章节列表
      final chapters = await appDb.bookChapterDao.getChapterList(book.bookUrl);

      if (!mounted) return;

      // 更新 ViewModel 中的章节列表
      ref.read(tocViewModelProvider.notifier).updateChapterList(chapters);

      // 初始化缓存文件名（对应原项目 initCacheFileNames Line 92-99）
      await _initCacheFileNames(book);

      // 滚动到当前章节（对应原项目 onListChanged Line 136-150）
      _scrollToCurrentChapter(chapters);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('加载章节失败: $e')));
    }
  }

  /// 初始化缓存文件名（对应原项目 initCacheFileNames Line 92-99）
  Future<void> _initCacheFileNames(Book book) async {
    try {
      final cacheFiles = await BookHelp.getChapterFiles(book);
      if (!mounted) return;
      setState(() {
        _cacheFileNames = cacheFiles.toSet();
      });
    } catch (e) {
      // 错误处理：静默失败，不影响主流程
    }
  }

  /// 滚动到当前章节（对应原项目 onListChanged Line 136-150）
  void _scrollToCurrentChapter(List<BookChapter> chapters) {
    if (chapters.isEmpty) return;

    int scrollPos = 0;
    for (int i = 0; i < chapters.length; i++) {
      if (chapters[i].index >= widget.durChapterIndex) {
        break;
      }
      scrollPos = i;
    }

    // 延迟滚动，确保列表已渲染
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients && scrollPos < chapters.length) {
        _scrollController.animateTo(
          scrollPos * 60.0, // 估算每项高度
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  /// 检查章节是否已缓存
  bool _isChapterCached(BookChapter chapter, bool isLocalBook) {
    // 本地书籍或卷名直接认为已缓存
    if (isLocalBook || chapter.isVolume) {
      return true;
    }
    // 检查缓存文件
    return _cacheFileNames.contains(chapter.getFileName());
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(tocViewModelProvider);
    final chapters = state.chapterList;
    final book = state.book;
    final isLocalBook = book?.isLocal ?? false;

    return Column(
      children: [
        // 顶部信息栏（对应原项目 Line 47-53）
        _buildChapterInfoBar(context, book),
        const Divider(height: 1),
        // 章节列表
        Expanded(
          child: chapters.isEmpty
              ? _buildEmptyView(context)
              : ListView.builder(
                  controller: _scrollController,
                  itemCount: chapters.length,
                  itemBuilder: (context, index) {
                    final chapter = chapters[index];
                    final isCurrentChapter =
                        chapter.index == widget.durChapterIndex;
                    final hasCache = _isChapterCached(chapter, isLocalBook);

                    return ChapterListAdapter(
                      chapter: chapter,
                      isCurrentChapter: isCurrentChapter,
                      hasCache: hasCache,
                      onTap: () {
                        // 跳转到章节（对应原项目 openChapter Line 174-183）
                        // 注意：chapterPos 始终为 0，因为从目录跳转时应该从章节开头开始阅读
                        // 原项目 ChapterListFragment.openChapter 也没有传递 chapterPos
                        Navigator.pop(
                          context,
                          TocActivityResult(
                            index: chapter.index,
                            chapterPos: 0, // 从章节开头开始阅读
                            chapterChanged:
                                chapter.index != widget.durChapterIndex,
                          ),
                        );
                      },
                      onLongPress: () {
                        // 显示章节标题（对应原项目 longToastOnUi Line 182-187）
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(chapter.title),
                            duration: const Duration(seconds: 2),
                          ),
                        );
                      },
                    );
                  },
                ),
        ),
      ],
    );
  }

  /// 构建章节信息栏
  Widget _buildChapterInfoBar(BuildContext context, book) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // 滚动到顶部（对应原项目 ivChapterTop.setOnClickListener Line 67-69）
          IconButton(
            icon: const Icon(Icons.keyboard_arrow_up),
            onPressed: () {
              _scrollController.animateTo(
                0,
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeInOut,
              );
            },
            tooltip: '滚动到顶部',
          ),
          // 当前章节信息（对应原项目 tvCurrentChapterInfo Line 86-87, 75-77）
          GestureDetector(
            onTap: () {
              // 滚动到当前章节
              final scrollPos = widget.durChapterIndex;
              if (_scrollController.hasClients) {
                _scrollController.animateTo(
                  scrollPos * 60.0, // 估算每项高度
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOut,
                );
              }
            },
            child: Text(
              book != null
                  ? '${book.durChapterTitle}(${widget.durChapterIndex + 1}/${book.totalChapterNum})'
                  : '第 ${widget.durChapterIndex + 1}/${widget.totalChapters} 章',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          // 滚动到底部（对应原项目 ivChapterBottom.setOnClickListener Line 70-74）
          IconButton(
            icon: const Icon(Icons.keyboard_arrow_down),
            onPressed: () {
              if (_scrollController.hasClients) {
                _scrollController.animateTo(
                  _scrollController.position.maxScrollExtent,
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeInOut,
                );
              }
            },
            tooltip: '滚动到底部',
          ),
        ],
      ),
    );
  }

  /// 构建空视图
  Widget _buildEmptyView(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.menu_book, size: 64, color: Colors.grey),
          const SizedBox(height: 16),
          Text('暂无章节', style: Theme.of(context).textTheme.titleMedium),
        ],
      ),
    );
  }
}
