import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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

  /// 滚动到顶部
  ///
  /// 目标 0 是精确值（minScrollExtent），单次 animateTo 即可平滑到达。
  void _scrollToTop() {
    if (!_scrollController.hasClients) return;
    const target = 0.0;
    _scrollController.animateTo(
      target,
      duration: Duration(
        milliseconds: _scrollDuration(target - _scrollController.offset),
      ),
      curve: Curves.easeOut,
    );
  }

  /// 滚动到底部
  ///
  /// **关键**：章节项高度可变（对齐原项目 item_chapter_list.xml 的 wrap_content：
  /// 字数/标签行条件显示），ListView.builder 懒加载下 `maxScrollExtent` 是基于已构建
  /// item 的估算值，滚动过程中会随 item 构建逐步增大。单次 `animateTo(maxScrollExtent)`
  /// 只能到达调用时刻的估算值，未到真实底部就停止 → 用户需多次点击 → "分次滚动"。
  ///
  /// 修复：循环动画至更新后的 maxScrollExtent，直到 remaining ≤ 1 真正到达底部。
  /// 各段使用 Curves.linear 且按固定 pps 计算时长，相邻段速度一致可无缝衔接，
  /// 视觉上呈一次连贯滚动而非分段。最多重试 10 次防止异常死循环。
  Future<void> _scrollToBottom() async {
    if (!_scrollController.hasClients) return;
    for (int i = 0; i < 10; i++) {
      if (!_scrollController.hasClients) return;
      final maxExtent = _scrollController.position.maxScrollExtent;
      final remaining = maxExtent - _scrollController.offset;
      if (remaining <= 1) break;
      await _scrollController.animateTo(
        maxExtent,
        duration: Duration(milliseconds: _scrollDuration(remaining)),
        curve: Curves.linear,
      );
    }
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
      final target = index * 60.0;
      _scrollController.animateTo(
        target,
        duration: Duration(
          milliseconds: _scrollDuration(target - _scrollController.offset),
        ),
        curve: Curves.easeOut,
      );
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
              : ListView.builder(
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
                if (_scrollController.hasClients) {
                  final target = durChapterIndex * 60.0;
                  _scrollController.animateTo(
                    target,
                    duration: Duration(
                      milliseconds: _scrollDuration(
                        target - _scrollController.offset,
                      ),
                    ),
                    curve: Curves.easeOut,
                  );
                }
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
