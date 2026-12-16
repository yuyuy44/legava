import 'package:legava/generated/i18n_keys.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:super_sliver_list/super_sliver_list.dart';
import 'package:legava/constants/event_bus.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/audio/audio_cache_key.dart';
import 'package:legava/utils/color_utils.dart';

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
  /// 目录 provider 已改为 family，需携带书籍地址才能取到对应实例
  final String bookUrl;

  const ChapterListFragment({super.key, required this.bookUrl});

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

  /// 折叠过滤结果缓存：目录可能上千章，滚动/书签事件会多次触发 build。
  List<BookChapter>? _visibleChaptersCache;
  List<BookChapter>? _visibleChaptersSource;
  Set<int>? _visibleChaptersFolded;
  String? _visibleChaptersKey;

  // SAVE_CONTENT event subscription (corresponds to ChapterListFragment.observeLiveBus)
  void Function()? _saveContentSub;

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
  ///
  /// 折叠后列表位置与章节序号不再一致，需经显示列表映射；
  /// 目标被折叠隐藏时先展开所在分卷（对应上游自动展开当前章节所在卷）。
  int? _resolveIndex(int index) {
    if (!_scrollController.hasClients) return null;
    final tocState = ref.read(tocProvider(widget.bookUrl));
    if (tocState.chapterList.isEmpty) return null;
    final visible = _visibleChapters(tocState);
    var position = visible.indexWhere((chapter) => chapter.index == index);
    if (position >= 0) return position;
    // 目标被折叠隐藏：展开所在分卷后重新映射
    final volumeIndex = _volumeIndexOf(tocState.chapterList, index);
    if (volumeIndex != null && tocState.foldedVolumes.contains(volumeIndex)) {
      unawaited(
        ref
            .read(tocProvider(widget.bookUrl).notifier)
            .toggleVolumeFold(volumeIndex),
      );
      final updated = ref.read(tocProvider(widget.bookUrl));
      position = _visibleChapters(updated)
          .indexWhere((chapter) => chapter.index == index);
      if (position >= 0) return position;
    }
    return null;
  }

  /// 滚动到顶部
  void _scrollToTop() => _jumpToIndex(0);

  /// 滚动到底部
  ///
  /// 用 alignment = 1.0 让最后一项的底部与视口底部对齐，确保完整露出。
  void _scrollToBottom() {
    final tocState = ref.read(tocProvider(widget.bookUrl));
    final visible = _visibleChapters(tocState);
    if (visible.isEmpty) return;
    _jumpToIndex(visible.last.index, alignment: 1.0);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _scrollToCurrentChapter(),
    );

    // Listen to SAVE_CONTENT event (corresponds to ChapterListFragment.observeLiveBus L101-118)
    // When chapter content is saved, update ViewModel.cacheFileNames
    _saveContentSub = observeEvent(EventBus.saveContent, (data) {
      if (data is! Map) return;
      final eventBook = data['book'];
      final chapter = data['chapter'];
      if (eventBook is! Book || chapter is! BookChapter) return;

      // Check if it's the current book
      final currentBook = ref.read(tocProvider(widget.bookUrl)).book;
      if (currentBook == null || eventBook.bookUrl != currentBook.bookUrl) {
        return;
      }

      // Add cache file name (corresponds to adapter.cacheFileNames.add)
      ref
          .read(tocProvider(widget.bookUrl).notifier)
          .addCacheFileName(chapter.getFileName());
    });
  }

  @override
  void dispose() {
    _saveContentSub?.call();
    _listController.dispose(); // ListController 继承 ChangeNotifier，需释放
    _scrollController.dispose();
    super.dispose();
  }

  // Scroll to current chapter (corresponds to onListChanged L136-150)
  void _scrollToCurrentChapter() {
    if (_hasScrolledToCurrent) return;
    final tocState = ref.read(tocProvider(widget.bookUrl));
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

  /// 折叠后的显示列表（分卷标题保留，折叠卷章节隐藏；搜索时忽略折叠）
  List<BookChapter> _visibleChapters(TocState tocState) {
    final cache = _visibleChaptersCache;
    if (cache != null &&
        identical(_visibleChaptersSource, tocState.chapterList) &&
        identical(_visibleChaptersFolded, tocState.foldedVolumes) &&
        _visibleChaptersKey == tocState.searchKey) {
      return cache;
    }
    final visible = TocNotifier.visibleChapters(
      tocState.chapterList,
      tocState.foldedVolumes,
      ignoreFold: tocState.searchKey.isNotEmpty,
    );
    _visibleChaptersCache = visible;
    _visibleChaptersSource = tocState.chapterList;
    _visibleChaptersFolded = tocState.foldedVolumes;
    _visibleChaptersKey = tocState.searchKey;
    return visible;
  }

  /// 目标章节所在的分卷索引（无分卷返回 null）
  int? _volumeIndexOf(List<BookChapter> chapters, int chapterIndex) {
    int? volumeIndex;
    for (final chapter in chapters) {
      if (chapter.index > chapterIndex) break;
      if (chapter.isVolume) volumeIndex = chapter.index;
    }
    return volumeIndex;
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
    if (cacheFileNames.contains(chapter.getFileName())) return true;
    // 音频缓存以 AudioCacheKey（章节 URL 的 MD5）标记
    return cacheFileNames.contains(AudioCacheKey.from(chapter).value);
  }

  @override
  Widget build(BuildContext context) {
    final tocState = ref.watch(tocProvider(widget.bookUrl));
    final chapters = _visibleChapters(tocState);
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
              : Scrollbar(
                  controller: _scrollController,
                  // Windows 桌面常驻滚动位置；移动端保持系统默认（滚动时出现）。
                  thumbVisibility:
                      Theme.of(context).platform == TargetPlatform.windows,
                  child: SuperListView.builder(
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
                        searchKey: tocState.searchKey,
                        isFolded:
                            chapter.isVolume &&
                            tocState.foldedVolumes.contains(chapter.index),
                        onToggleFold: chapter.isVolume
                            ? () {
                                unawaited(
                                  ref
                                      .read(
                                        tocProvider(widget.bookUrl).notifier,
                                      )
                                      .toggleVolumeFold(chapter.index),
                                );
                              }
                            : null,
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
    // 取当前主题的底部栏背景色：直接读 colorBottomBackground 只会拿到日间值，
    // 夜间模式下这条底部信息栏会变成浅色（与书籍详情页同一个坑）。
    final bbg = Color(AppConfig.instance.curBottomBackgroundColor);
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
                      : I18nFmt.chapterIndexArg(durChapterIndex + 1),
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
