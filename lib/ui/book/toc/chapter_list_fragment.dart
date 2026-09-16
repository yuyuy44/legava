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

  /// super_sliver_list 的列表控制器：支持按 index 定位。
  ///
  /// 官方 ScrollController 只能按像素滚动，而章节项高度可变（字数/标签行条件
  /// 显示），此前只能以 `index * 60.0` 估算像素，并靠循环修正 maxScrollExtent。
  /// 现在可直接按章节序号定位，无需任何像素换算。
  ///
  /// 对应原项目 `UpLinearLayoutManager.scrollToPositionWithOffset(...)`。
  final _listController = ListController();

  bool _hasScrolledToCurrent = false;

  // SAVE_CONTENT event subscription (corresponds to ChapterListFragment.observeLiveBus)
  StreamSubscription? _saveContentSub;

  /// 过渡动画时长上限（ms）
  /// 定位到指定章节（瞬时，无动画）
  ///
  /// [alignment] 0.0 = 目标项顶部对齐视口顶部，1.0 = 底部对齐视口底部。
  ///
  /// **对齐原项目**：`ChapterListFragment` 的三个定位入口均使用
  /// `UpLinearLayoutManager.scrollToPositionWithOffset(...)`，为瞬时定位，
  /// **没有任何滚动动画**。故本端同样瞬时定位，不加过渡。
  ///
  /// 另注：不使用 `ListController.animateToItem`——它是 fire-and-forget，
  /// 内部 Ticker 无法释放，会在滚动中退出页面时触发断言。瞬时定位则完全
  /// 不存在该问题。
  void _jumpToIndex(int index, {double alignment = 0.0}) {
    final target = _resolveIndex(index);
    if (target == null) return;

    _listController.jumpToItem(
      index: target,
      scrollController: _scrollController,
      alignment: alignment,
    );
  }

  /// 按序号定位到章节的公共前置检查
  int? _resolveIndex(int index) {
    if (!_scrollController.hasClients) return null;
    final count = ref.read(tocViewModelProvider).chapterList.length;
    if (count == 0) return null;
    return index.clamp(0, count - 1);
  }



  /// 滚动到顶部
  void _scrollToTop() => _jumpToIndex(0);

  /// 滚动到底部
  ///
  /// 用 alignment = 1.0 让最后一项的底部与视口底部对齐，确保完整露出。
  void _scrollToBottom() {
    final count = ref.read(tocViewModelProvider).chapterList.length;
    if (count == 0) return;
    _jumpToIndex(count - 1, alignment: 1.0);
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
      // 首次进入目录是自动定位，用无动画版本：
      // 用户在动画进行中关闭页面会触发 Ticker 泄漏断言（详见 _jumpToIndex）。
      _jumpToIndex(index);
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
              // 原项目布局无空状态视图（chapter_list_empty 仅用于
              // TocEmptyException 与 Toast）。此处**保留空状态页**：
              // 空目录时给出明确图示与文案，体验优于一片空白，
              // 属合理且更优的增强，不必强制对齐原项目。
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
                _jumpToIndex(durChapterIndex);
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

  /// 空目录时的占位视图
  ///
  /// 原项目无此视图（布局中只有列表与底部栏），但空目录时一片空白
  /// 体验较差。保留本视图作为合理增强，不做强制对齐。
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
