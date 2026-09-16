import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:super_sliver_list/super_sliver_list.dart';
import 'package:legava_flutter/constants/event_bus.dart' as event_bus;
import 'package:legava_flutter/data/entities/book.dart';
import 'package:legava_flutter/data/entities/book_chapter.dart';
import 'package:legava_flutter/helpers/config/app_config.dart';
import 'package:legava_flutter/utils/color_utils.dart';
import 'package:legava_flutter/utils/event_bus_extensions.dart';
import 'package:legava_flutter/utils/app_i18n.dart';
import 'chapter_list_adapter.dart';
import 'toc_activity_result.dart';
import 'toc_view_model.dart';

/// Chapter list fragment - corresponds to original ChapterListFragment.kt
///
/// Design notes (aligned with original):
/// 1. Share TocViewModel via ConsumerState (original uses activityViewModels)
/// 2. durChapterIndex comes from TocViewModel.book.durChapterIndex
/// 3. cacheFileNames is owned by TocViewModel (corresponds to ChapterListAdapter.cacheFileNames)
/// 4. displayTitleMap is owned by TocViewModel (corresponds to ChapterListAdapter.displayTitleMap)
/// 5. openChapter directly calls Navigator.pop with TocActivityResult (corresponds to activity.setResult + finish)
/// 6. Listens to SAVE_CONTENT event to update cacheFileNames (corresponds to observeLiveBus)
class ChapterListFragment extends ConsumerStatefulWidget {
  const ChapterListFragment({super.key});

  @override
  ConsumerState<ChapterListFragment> createState() =>
      _ChapterListFragmentState();
}

class _ChapterListFragmentState extends ConsumerState<ChapterListFragment> {
  final _scrollController = ScrollController();

  /// super_sliver_list 的列表控制器：支持按 index 跳转/动画定位。
  ///
  /// 官方 ScrollController 只能按像素滚动，而章节项高度可变（字数/标签行条件
  /// 显示），此前只能以 `index * 60.0` 估算像素，并靠循环修正 maxScrollExtent。
  /// 改用 animateToItem 后可直接按章节序号定位，无需任何像素换算。
  final _listController = ListController();

  bool _hasScrolledToCurrent = false;

  // SAVE_CONTENT event subscription (corresponds to ChapterListFragment.observeLiveBus)
  StreamSubscription? _saveContentSub;

  /// 计算滚动动画时长（对齐原项目 RecyclerView LinearSmoothScroller 的匀速行为）
  ///
  /// 原项目使用 LinearSmoothScroller 以固定像素/秒速率匀速滚动，时长与距离成正比。
  /// Flutter 端若对超大距离使用固定短时长（如 300ms），animateTo 的目标速度会
  /// 超出 ScrollPhysics 的最大 fling 速度，被弹道模拟分段钳制，表现为"卡顿、分次滚动"。
  /// 此处按固定速率计算时长并限定上下限，保证长距离滚动连贯流畅。
  int _scrollDuration(double distance) {
    const pixelsPerSecond = 5000.0;
    final ms = (distance.abs() / pixelsPerSecond * 1000).round();
    return ms.clamp(250, 6000);
  }

  /// 动画定位到指定章节
  ///
  /// 使用 super_sliver_list 的 [ListController.animateToItem]：即便目标项在视口外、
  /// 尚未构建或布局，也能可靠滚过去。相比原先用 `index * 60.0` 估算像素、
  /// 再循环 10 次修正 maxScrollExtent 的做法，既精确又无需任何像素换算。
  ///
  /// [alignment] 0.0 = 目标项顶部对齐视口顶部，1.0 = 底部对齐视口底部。
  void _animateToIndex(int index, {double alignment = 0.0}) {
    if (!_scrollController.hasClients) return;
    final count = ref.read(tocViewModelProvider).chapterList.length;
    if (count == 0) return;

    _listController.animateToItem(
      index: index.clamp(0, count - 1),
      scrollController: _scrollController,
      alignment: alignment,
      duration: (distance) => Duration(milliseconds: _scrollDuration(distance)),
      curve: (distance) => Curves.easeOut,
    );
  }

  /// 滚动到顶部
  void _scrollToTop() => _animateToIndex(0);

  /// 滚动到底部
  ///
  /// 用 alignment = 1.0 让最后一项的底部与视口底部对齐，确保完整露出。
  void _scrollToBottom() {
    final count = ref.read(tocViewModelProvider).chapterList.length;
    if (count == 0) return;
    _animateToIndex(count - 1, alignment: 1.0);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _scrollToCurrentChapter(),
    );

    // Listen to SAVE_CONTENT event (corresponds to ChapterListFragment.observeLiveBus L101-118)
    // When chapter content is saved, update ViewModel.cacheFileNames
    _saveContentSub = eventBus.listen(event_bus.EventBus.saveContent, (data) {
      if (data is! Map) return;
      final eventBook = data['book'];
      final chapter = data['chapter'];
      if (eventBook is! Book || chapter is! BookChapter) return;

      // Check if it's the current book
      final currentBook = ref.read(tocViewModelProvider).book;
      if (currentBook == null || eventBook.bookUrl != currentBook.bookUrl) {
        return;
      }

      // Add cache file name (corresponds to adapter.cacheFileNames.add)
      ref
          .read(tocViewModelProvider.notifier)
          .addCacheFileName(chapter.getFileName());
    });
  }

  @override
  void dispose() {
    _saveContentSub?.cancel();
    _listController.dispose(); // ListController 继承 ChangeNotifier，需释放
    _scrollController.dispose();
    super.dispose();
  }

  // Scroll to current chapter (corresponds to onListChanged L136-150)
  void _scrollToCurrentChapter() {
    if (_hasScrolledToCurrent) return;
    final tocState = ref.read(tocViewModelProvider);
    final index = tocState.currentChapterIndex;
    if (index != null &&
        index < tocState.chapterList.length &&
        _scrollController.hasClients) {
      _hasScrolledToCurrent = true;
      _animateToIndex(index);
    }
  }

  // Check if chapter is cached (corresponds to ChapterListAdapter.upHasCache)
  bool _isChapterCached(
    BookChapter chapter,
    bool isLocalBook,
    Set<String> cacheFileNames,
  ) {
    // Local books or volume titles are considered cached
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

    return Column(
      children: [
        // Chapter list
        Expanded(
          child: chapters.isEmpty
              ? _buildEmptyView(context)
              : SuperListView.builder(
                  listController: _listController,
                  controller: _scrollController,
                  itemCount: chapters.length,
                  addAutomaticKeepAlives: false,
                  itemBuilder: (context, index) {
                    final chapter = chapters[index];
                    final isCurrent = chapter.index == currentChapterIndex;
                    final hasCache = _isChapterCached(
                      chapter,
                      isLocalBook,
                      cacheFileNames,
                    );
                    // Get display title (corresponds to ChapterListAdapter.getDisplayTitle)
                    final displayTitle =
                        displayTitleMap[chapter.title] ?? chapter.title;

                    return ChapterListAdapter(
                      chapter: chapter,
                      isCurrentChapter: isCurrent,
                      hasCache: hasCache,
                      displayTitle: displayTitle,
                      onTap: () => _openChapter(chapter, currentChapterIndex),
                      onLongPress: () {
                        // Show chapter title (corresponds to longToastOnUi L182-187)
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(displayTitle),
                            duration: const Duration(seconds: 2),
                          ),
                        );
                      },
                    );
                  },
                ),
        ),
        // Bottom info bar (corresponds to fragment_chapter_list.xml ll_chapter_base_info)
        _buildChapterInfoBar(context, book, currentChapterIndex),
      ],
    );
  }

  // Open chapter (corresponds to ChapterListFragment.openChapter L174-183)
  // chapterPos is always 0 because jumping from toc should start at chapter beginning
  void _openChapter(BookChapter chapter, int? currentChapterIndex) {
    Navigator.pop(
      context,
      TocActivityResult(
        index: chapter.index,
        chapterPos: 0,
        chapterChanged: chapter.index != currentChapterIndex,
      ),
    );
  }

  // Build bottom chapter info bar (corresponds to fragment_chapter_list.xml ll_chapter_base_info)
  Widget _buildChapterInfoBar(
    BuildContext context,
    Book? book,
    int? currentChapterIndex,
  ) {
    // Corresponds to ChapterListFragment.kt:47-52
    final bbg = Color(AppConfig.instance.colorBottomBackground);
    final btc = ColorUtils.getPrimaryTextColor(ColorUtils.isColorLight(bbg));
    final durChapterIndex = currentChapterIndex ?? 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: bbg,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            offset: const Offset(0, -1),
            blurRadius: 3,
          ),
        ],
      ),
      child: Row(
        children: [
          // Current chapter info (corresponds to tv_current_chapter_info, weight=1)
          Expanded(
            child: GestureDetector(
              onTap: () {
                // Click to scroll to current chapter
                _animateToIndex(durChapterIndex);
              },
              child: Container(
                height: 36,
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text(
                  // Corresponds to ChapterListFragment.kt:86-87
                  // "${book.durChapterTitle}(${book.durChapterIndex + 1}/${book.simulatedTotalChapterNum()})"
                  book != null
                      ? '${book.durChapterTitle}(${durChapterIndex + 1}/${book.simulatedTotalChapterNum()})'
                      : AppI18n.tFormat('chapter_index_arg', [
                          durChapterIndex + 1,
                        ]),
                  style: TextStyle(fontSize: 12, color: btc),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ),
          // Top button (corresponds to iv_chapter_top)
          SizedBox(
            width: 36,
            height: 36,
            child: IconButton(
              icon: Icon(Icons.arrow_drop_up, color: btc),
              padding: EdgeInsets.zero,
              onPressed: _scrollToTop,
              tooltip: 'go_to_top'.getString(context),
            ),
          ),
          // Bottom button (corresponds to iv_chapter_bottom)
          SizedBox(
            width: 36,
            height: 36,
            child: IconButton(
              icon: Icon(Icons.arrow_drop_down, color: btc),
              padding: EdgeInsets.zero,
              onPressed: _scrollToBottom,
              tooltip: 'go_to_bottom'.getString(context),
            ),
          ),
        ],
      ),
    );
  }

  // Build empty view
  Widget _buildEmptyView(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.menu_book, size: 64, color: Colors.grey),
          const SizedBox(height: 16),
          Text(
            'chapter_list_empty'.getString(context),
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ],
      ),
    );
  }
}
