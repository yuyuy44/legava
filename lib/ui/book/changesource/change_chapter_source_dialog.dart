import 'package:legava/generated/i18n_keys.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:legava/ui/widget/empty_view.dart'; // EmptyView（统一空态）
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:super_sliver_list/super_sliver_list.dart';
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/data/entities/search_book.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/ui/book/changesource/word_count_filter_dialog.dart';
import 'package:legava/helpers/config/source_config.dart';
import 'package:legava/ui/book/source/edit/book_source_edit_activity.dart';
import 'package:legava/ui/widget/popup_action.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/utils/color_utils.dart';

import '../info/book_info_view_model.dart';
import 'change_chapter_source_view_model.dart';
import 'change_chapter_toc_adapter.dart';
import 'change_source_adapter.dart';

import 'package:legava/utils/app_toast.dart';

/// 章节换源对话框 - 对应原 Android 项目的 ChangeChapterSourceDialog
///
/// 对齐原项目功能：
/// - 全屏宽度对话框（对应原项目 setLayout(1f, MATCH_PARENT)）
/// - 顶部搜索框筛选源（对应原项目 menu_screen SearchView）
/// - 开始/停止搜索按钮（对应原项目 menu_start_stop）
/// - 菜单项：刷新列表、分组选择、关闭等（对应原项目 change_source.xml）
/// - 长按菜单：置顶、置底、编辑源、禁用源、删除源（对应原项目 change_source_item.xml）
/// - 底部信息栏：当前源按钮、跳到顶部、跳到底部（对应原项目 ll_bottom_bar）
/// - TOC 面板：点击源后弹出章节列表，用户选择目标章节后获取内容替换
///   （对应原项目 clToc / recyclerViewToc / ivHideToc）
class ChangeChapterSourceDialog extends ConsumerStatefulWidget {
  final String bookUrl;
  final int chapterIndex;
  final String chapterTitle;
  final Function(String content)?
  onContentReplaced; // 对应原项目 CallBack.replaceContent

  const ChangeChapterSourceDialog({
    super.key,
    required this.bookUrl,
    required this.chapterIndex,
    required this.chapterTitle,
    this.onContentReplaced,
  });

  @override
  ConsumerState<ChangeChapterSourceDialog> createState() =>
      _ChangeChapterSourceDialogState();
}

class _ChangeChapterSourceDialogState
    extends ConsumerState<ChangeChapterSourceDialog> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ScrollController _tocScrollController = ScrollController();
  final FocusNode _searchFocusNode = FocusNode();

  /// 按序号定位用（对应原项目 LinearLayoutManager.scrollToPositionWithOffset）
  final ListController _listController = ListController();

  /// 保存 ChangeChapterSourceViewModel 引用，用于 dispose 中安全访问
  /// （对应 Riverpod 规范：dispose 中不可使用 ref）
  ChangeChapterSourceViewModel? _chapterSourceNotifier;

  @override
  void initState() {
    super.initState();
    // 在 initState 中保存 notifier 引用，dispose 中不可使用 ref
    _chapterSourceNotifier = ref.read(
      changeChapterSourceViewModelProvider(
        widget.bookUrl,
        widget.chapterIndex,
      ).notifier,
    );

    // 初始化
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final notifier = ref.read(
        changeChapterSourceViewModelProvider(
          widget.bookUrl,
          widget.chapterIndex,
        ).notifier,
      );
      unawaited(notifier.initChapter());

      // 设置搜索完成回调（对应原项目 searchFinishCallback）
      notifier.searchFinishCallback = (isEmpty) {
        if (!mounted) return;
        if (isEmpty) {
          final searchGroup = AppConfig.instance.searchGroup;
          if (searchGroup.isNotEmpty) {
            unawaited(
              showDialog(
                context: context,
                builder: (context) => AlertDialog(
                  title: Text('search_result_empty'.getString(context)),
                  content: Text(I18nFmt.searchEmptySwitchAllGroup(searchGroup)),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text('cancel'.getString(context)),
                    ),
                    TextButton(
                      onPressed: () {
                        Navigator.pop(context);
                        unawaited(notifier.changeToAllGroup());
                      },
                      child: Text('confirm'.getString(context)),
                    ),
                  ],
                ),
              ),
            );
          }
        }
      };
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _listController.dispose(); // ListController 继承 ChangeNotifier，需释放
    _scrollController.dispose();
    _tocScrollController.dispose();
    _searchFocusNode.dispose();
    // 对应原项目 onDestroy: 清除 searchFinishCallback
    // 使用 initState 中保存的引用，避免 dispose 中使用 ref（Riverpod 规范）
    _chapterSourceNotifier?.searchFinishCallback = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(
      changeChapterSourceViewModelProvider(widget.bookUrl, widget.chapterIndex),
    );
    final notifier = ref.read(
      changeChapterSourceViewModelProvider(
        widget.bookUrl,
        widget.chapterIndex,
      ).notifier,
    );
    final displayResults = notifier.filteredResults;

    // 全屏宽度对话框（对应原项目 setLayout(1f, MATCH_PARENT)）
    return PopScope(
      // 返回键拦截：TOC 面板可见时先隐藏面板，否则关闭对话框
      // 对应原项目 onBackPressedDispatcher.addCallback
      canPop: !state.tocVisible,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && state.tocVisible) {
          notifier.hideToc();
        }
      },
      child: Dialog(
        insetPadding: const EdgeInsets.symmetric(vertical: 24),
        child: SizedBox(
          width: MediaQuery.of(context).size.width,
          height: MediaQuery.of(context).size.height - 48,
          child: Column(
            children: [
              // 标题栏（对应原项目 toolBar）
              _buildTitleBar(state, notifier),

              // 进度条（对应原项目 refreshProgressBar）
              if (state.isLoading) const LinearProgressIndicator(),

              // 搜索栏（对应原项目 initSearchView / menu_screen SearchView）
              _buildSearchBar(state, notifier),

              // 搜索结果列表 / TOC 面板
              Expanded(
                child: state.tocVisible
                    ? _buildTocPanel(state, notifier)
                    : _buildSourceList(state, notifier, displayResults),
              ),

              // 底部信息栏（对应原项目 ll_bottom_bar）
              _buildBottomBar(state, notifier, displayResults),
            ],
          ),
        ),
      ),
    );
  }

  /// 构建 TOC 面板（对应原项目 clToc）
  ///
  /// 显示选中源的章节列表，用户点击章节后获取内容替换
  Widget _buildTocPanel(
    ChangeChapterSourceState state,
    ChangeChapterSourceViewModel notifier,
  ) {
    return Stack(
      children: [
        // 章节列表（对应原项目 recyclerViewToc）
        Column(
          children: [
            // TOC 标题栏（对应原项目 ivHideToc 附近的标题区域）
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerLow,
                border: Border(
                  bottom: BorderSide(
                    color: Theme.of(context).dividerColor,
                    width: 0.5,
                  ),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      state.selectedSearchBook?.originName ?? '',
                      style: Theme.of(context).textTheme.titleSmall,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  // 批量缓存选中章节（对应上游 startBatchCaching）
                  if (state.selectedTocIndexes.isNotEmpty)
                    IconButton(
                      icon: const Icon(Icons.playlist_add_check, size: 20),
                      tooltip: 'change_source_batch'.getString(context),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 32,
                        minHeight: 32,
                      ),
                      onPressed: () => unawaited(notifier.startBatchCache()),
                    ),
                  // 隐藏 TOC 面板按钮（对应原项目 ivHideToc）
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    tooltip: 'close_toc'.getString(context),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                    onPressed: () => notifier.hideToc(),
                  ),
                ],
              ),
            ),
            // 章节列表
            Expanded(
              child: state.loadingToc
                  ? const Center(child: CircularProgressIndicator())
                  : state.tocList.isEmpty
                  ? EmptyView(text: 'no_chapter'.getString(context))
                  : ListView.builder(
                      controller: _tocScrollController,
                      itemCount: state.tocList.length,
                      itemBuilder: (context, index) {
                        final chapter = state.tocList[index];
                        final isCurrentChapter = index == state.durChapterIndex;
                        return ChangeChapterTocAdapter(
                          chapter: chapter,
                          isCurrentChapter: isCurrentChapter,
                          isSelected: state.selectedTocIndexes.contains(index),
                          onTap: state.selectedTocIndexes.isEmpty
                              ? () => _onTocChapterClick(chapter, state)
                              : () => notifier.toggleTocSelection(index),
                          onLongPress: () => notifier.toggleTocSelection(index),
                        );
                      },
                    ),
            ),
          ],
        ),
        // 加载中覆盖层（对应原项目 loadingToc）
        if (state.loadingToc && state.tocList.isNotEmpty)
          const ColoredBox(
            color: Colors.black26,
            child: Center(child: CircularProgressIndicator()),
          ),
      ],
    );
  }

  /// 构建源列表（搜索结果）
  Widget _buildSourceList(
    ChangeChapterSourceState state,
    ChangeChapterSourceViewModel notifier,
    List<SearchBook> displayResults,
  ) {
    return state.isLoading && displayResults.isEmpty
        ? Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 16),
                Text(state.progressText),
              ],
            ),
          )
        : state.error != null
        ? Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(I18nFmt.errorArg(state.error)),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () => notifier.retrySearch(),
                  child: Text('retry'.getString(context)),
                ),
              ],
            ),
          )
        : displayResults.isEmpty
        ? EmptyView(text: 'no_search_results'.getString(context))
        : SuperListView.builder(
            listController: _listController,
            controller: _scrollController,
            itemCount: displayResults.length,
            itemBuilder: (context, index) {
              final searchBook = displayResults[index];
              final isChecked = searchBook.origin == state.currentSourceUrl;
              final bookScore = SourceConfig.getBookScore(
                searchBook.origin,
                searchBook.name,
                searchBook.author,
              );

              return ChangeSourceAdapter(
                searchBook: searchBook,
                isChecked: isChecked,
                bookScore: bookScore,
                onTap: () => _onSelectSource(searchBook),
                onLongPress: () => _showLongPressMenu(searchBook),
                onViewSource: () {
                  Navigator.pop(context);
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => BookSourceEditActivity(
                        bookSourceUrl: searchBook.origin,
                      ),
                    ),
                  );
                },
                onEditSource: () {
                  Navigator.pop(context);
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => BookSourceEditActivity(
                        bookSourceUrl: searchBook.origin,
                      ),
                    ),
                  );
                },
                onTopSource: () {
                  unawaited(notifier.topSource(searchBook));
                },
                onBottomSource: () {
                  unawaited(notifier.bottomSource(searchBook));
                },
                onSetScore: (score) {
                  SourceConfig.setBookScore(
                    searchBook.origin,
                    searchBook.name,
                    searchBook.author,
                    score,
                  );
                  setState(() {});
                },
              );
            },
          );
  }

  /// 构建标题栏（对应原项目 toolBar）
  Widget _buildTitleBar(
    ChangeChapterSourceState state,
    ChangeChapterSourceViewModel notifier,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primaryContainer,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.chapterTitle,
                  style: Theme.of(context).textTheme.titleMedium,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          // 开始/停止搜索按钮（对应原项目 menu_start_stop）
          IconButton(
            icon: Icon(state.isLoading ? Icons.stop : Icons.refresh),
            tooltip: state.isLoading
                ? 'stop'.getString(context)
                : 'refresh'.getString(context),
            onPressed: () => notifier.startOrStopSearch(),
          ),
          // 菜单按钮（对应原项目 toolBar menu）
          PopupMenuButton<String>(
            onSelected: (value) => _handleMenuAction(value),
            itemBuilder: (context) => [
              // 检查作者（对应原项目 menu_check_author）
              AccentCheckedPopupMenuItem<String>(
                value: 'check_author',
                checked: AppConfig().changeSourceCheckAuthor,
                label: 'checkAuthor'.getString(context),
              ),
              // 加载字数（对应原项目 menu_load_word_count）
              AccentCheckedPopupMenuItem<String>(
                value: 'load_word_count',
                checked: AppConfig().changeSourceLoadWordCount,
                label: 'load_word_count'.getString(context),
              ),
              // 加载详情（对应原项目 menu_load_info）
              AccentCheckedPopupMenuItem<String>(
                value: 'load_info',
                checked: AppConfig().changeSourceLoadInfo,
                label: 'load_info'.getString(context),
              ),
              // 加载目录（对应原项目 menu_load_toc）
              AccentCheckedPopupMenuItem<String>(
                value: 'load_toc',
                checked: AppConfig().changeSourceLoadToc,
                label: 'load_toc'.getString(context),
              ),
              // 响应时间排序（对应原项目 menu_sort_respond_time）
              AccentCheckedPopupMenuItem<String>(
                value: 'sort_respond_time',
                checked: AppConfig().changeSourceSortRespondTime,
                label: 'sort_respond_time'.getString(context),
              ),
              // 字数过滤（对应原项目 menu_word_count_filter）
              PopupMenuItem<String>(
                value: 'word_count_filter',
                child: Text('word_count_filter'.getString(context)),
              ),
              const PopupMenuDivider(),
              // 书源管理（对应原项目 menu_source_manage）
              PopupMenuItem(
                value: 'source_manage',
                child: Text('book_source_manage'.getString(context)),
              ),
              // 刷新列表（对应原项目 menu_refresh_list）
              PopupMenuItem(
                value: 'refresh_list',
                child: Text('refresh_list'.getString(context)),
              ),
              // 分组筛选（对应原项目 menu_group）
              PopupMenuItem<String>(
                value: 'group',
                child: Row(
                  children: [
                    Text('group'.getString(context)),
                    const SizedBox(width: 8),
                    Text(
                      state.selectedGroup.isEmpty
                          ? 'all'.getString(context)
                          : '(${state.selectedGroup})',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              // 关闭（对应原项目 menu_close）
              PopupMenuItem(
                value: 'close',
                child: Text('close'.getString(context)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 构建搜索栏（对应原项目 initSearchView / menu_screen SearchView）
  Widget _buildSearchBar(
    ChangeChapterSourceState state,
    ChangeChapterSourceViewModel notifier,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: TextField(
        controller: _searchController,
        focusNode: _searchFocusNode,
        decoration: InputDecoration(
          hintText: 'screen_source'.getString(context),
          prefixIcon: const Icon(Icons.search, size: 20),
          suffixIcon: _searchController.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear, size: 20),
                  onPressed: () {
                    _searchController.clear();
                    notifier.screen('');
                  },
                )
              : null,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 8),
          border: const OutlineInputBorder(),
        ),
        onChanged: (value) {
          // 实时筛选搜索结果（对应原项目 onQueryTextChange -> viewModel.screen）
          notifier.screen(value);
          setState(() {});
        },
      ),
    );
  }

  /// 构建底部信息栏（对应原项目 ll_bottom_bar）
  Widget _buildBottomBar(
    ChangeChapterSourceState state,
    ChangeChapterSourceViewModel notifier,
    List<SearchBook> displayResults,
  ) {
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(
          top: BorderSide(color: Theme.of(context).dividerColor, width: 0.5),
        ),
      ),
      child: Row(
        children: [
          // 当前源按钮（对应原项目 tvDur）
          Expanded(
            child: InkWell(
              onTap: () => _scrollToCurrentSource(state, displayResults),
              child: Text(
                state.currentSourceName,
                style: TextStyle(
                  fontSize: 12,
                  color: ColorUtils.getPrimaryTextColor(
                    Theme.of(context).brightness == Brightness.light,
                  ),
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          // 跳到顶部（对应原项目 ivTop）
          IconButton(
            icon: Icon(
              Icons.arrow_drop_up,
              size: 24,
              color: Theme.of(context).textTheme.bodySmall?.color,
            ),
            tooltip: 'go_to_top'.getString(context),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            onPressed: () {
              // 对齐原项目 ivTop: recyclerView.scrollToPosition(0) —— 瞬时
              final controller = state.tocVisible
                  ? _tocScrollController
                  : _scrollController;
              if (controller.hasClients) {
                controller.jumpTo(0);
              }
            },
          ),
          // 跳到底部（对应原项目 ivBottom）
          IconButton(
            icon: Icon(
              Icons.arrow_drop_down,
              size: 24,
              color: Theme.of(context).textTheme.bodySmall?.color,
            ),
            tooltip: 'go_to_bottom'.getString(context),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            onPressed: () {
              // 对齐原项目 ivBottom:
              // recyclerView.scrollToPosition(adapter.itemCount - 1) —— 瞬时
              final controller = state.tocVisible
                  ? _tocScrollController
                  : _scrollController;
              if (controller.hasClients) {
                controller.jumpTo(controller.position.maxScrollExtent);
              }
            },
          ),
        ],
      ),
    );
  }

  /// 处理菜单操作（对应原项目 onMenuItemClick）
  void _handleMenuAction(String action) {
    final notifier = ref.read(
      changeChapterSourceViewModelProvider(
        widget.bookUrl,
        widget.chapterIndex,
      ).notifier,
    );
    switch (action) {
      case 'check_author':
        AppConfig().changeSourceCheckAuthor =
            !AppConfig().changeSourceCheckAuthor;
        unawaited(notifier.retrySearch());
        break;
      case 'load_word_count':
        AppConfig().changeSourceLoadWordCount =
            !AppConfig().changeSourceLoadWordCount;
        break;
      case 'load_info':
        AppConfig().changeSourceLoadInfo = !AppConfig().changeSourceLoadInfo;
        break;
      case 'load_toc':
        AppConfig().changeSourceLoadToc = !AppConfig().changeSourceLoadToc;
        break;
      case 'sort_respond_time':
        AppConfig().changeSourceSortRespondTime =
            !AppConfig().changeSourceSortRespondTime;
        setState(() {});
        unawaited(notifier.refresh());
        break;
      case 'word_count_filter':
        unawaited(
          showChangeSourceWordCountFilter(
            context: context,
            onChanged: () {
              if (!mounted) return;
              setState(() {});
              unawaited(notifier.refresh());
            },
          ),
        );
        break;
      case 'source_manage':
        Navigator.of(context).pushNamed('/book/source/manage');
        break;
      case 'refresh_list':
        unawaited(notifier.refresh());
        break;
      case 'group':
        _showGroupMenu();
        break;
      case 'close':
        Navigator.pop(context);
        break;
    }
  }

  /// 显示分组筛选菜单（对应原项目 upGroupMenu）
  void _showGroupMenu() {
    final state = ref.read(
      changeChapterSourceViewModelProvider(widget.bookUrl, widget.chapterIndex),
    );
    final notifier = ref.read(
      changeChapterSourceViewModelProvider(
        widget.bookUrl,
        widget.chapterIndex,
      ).notifier,
    );

    unawaited(
      showModalBottomSheet(
        context: context,
        builder: (context) => SafeArea(
          child: RadioGroup<String>(
            groupValue: state.selectedGroup,
            onChanged: (value) {
              Navigator.pop(context);
              if (value == null || value.isEmpty) {
                unawaited(notifier.changeToAllGroup());
              } else {
                unawaited(notifier.changeGroup(value));
              }
            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 全部书源（对应原项目 R.string.all_source）
                ListTile(
                  leading: const Radio<String>(value: ''),
                  title: Text('all_source'.getString(context)),
                  onTap: () {
                    Navigator.pop(context);
                    unawaited(notifier.changeToAllGroup());
                  },
                ),
                // 分组列表（对应原项目 groups.forEach）
                ...state.groups.map(
                  (group) => ListTile(
                    leading: Radio<String>(value: group),
                    title: Text(group),
                    onTap: () {
                      Navigator.pop(context);
                      unawaited(notifier.changeGroup(group));
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 长按菜单（对应原项目 change_source_item.xml）
  ///
  /// 包含：置顶、置底、编辑源、禁用源、删除源
  void _showLongPressMenu(SearchBook searchBook) {
    final notifier = ref.read(
      changeChapterSourceViewModelProvider(
        widget.bookUrl,
        widget.chapterIndex,
      ).notifier,
    );
    final bookScore = SourceConfig.getBookScore(
      searchBook.origin,
      searchBook.name,
      searchBook.author,
    );

    unawaited(
      showModalBottomSheet(
        context: context,
        builder: (context) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 置顶（对应原项目 menu_top_source）
              ListTile(
                leading: const Icon(Icons.arrow_upward),
                title: Text('to_top'.getString(context)),
                onTap: () {
                  Navigator.pop(context);
                  unawaited(notifier.topSource(searchBook));
                },
              ),
              // 置底（对应原项目 menu_bottom_source）
              ListTile(
                leading: const Icon(Icons.arrow_downward),
                title: Text('to_bottom'.getString(context)),
                onTap: () {
                  Navigator.pop(context);
                  unawaited(notifier.bottomSource(searchBook));
                },
              ),
              // 编辑源（对应原项目 menu_edit_source）
              ListTile(
                leading: const Icon(Icons.edit),
                title: Text('edit_source'.getString(context)),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.of(this.context).push(
                    MaterialPageRoute(
                      builder: (context) => BookSourceEditActivity(
                        bookSourceUrl: searchBook.origin,
                      ),
                    ),
                  );
                },
              ),
              const Divider(),
              // 禁用源（对应原项目 menu_disable_source）
              ListTile(
                leading: const Icon(Icons.block),
                title: Text('disable_source'.getString(context)),
                onTap: () {
                  Navigator.pop(context);
                  unawaited(notifier.disableSource(searchBook));
                },
              ),
              // 删除源（对应原项目 menu_delete_source）
              ListTile(
                leading: Icon(
                  Icons.delete,
                  color: Theme.of(this.context).colorScheme.error,
                ),
                title: Text(
                  'delete_source'.getString(context),
                  style: TextStyle(
                    color: Theme.of(this.context).colorScheme.error,
                  ),
                ),
                onTap: () async {
                  // 提前捕获 Navigator/ScaffoldMessenger，避免跨 await 使用 BuildContext
                  final navigator = Navigator.of(context);
                  Navigator.pop(context);
                  if (!mounted) return;
                  // 对应原项目 ChangeChapterSourceDialog.deleteSource Line 346-353:
                  // viewModel.del(searchBook)
                  // if (oldBookUrl == searchBook.bookUrl) {
                  //     viewModel.autoChangeSource(callBack?.oldBook?.type) { book, toc, source ->
                  //         callBack?.changeTo(source, book, toc)
                  //     }
                  // }
                  await notifier.deleteSource(searchBook);
                  if (!mounted) return;
                  // 删除的是当前章节所使用的源时，自动换源
                  if (widget.bookUrl == searchBook.bookUrl) {
                    // bookType 使用被删除源的 type（与原项目 oldBook.type 语义一致：
                    // 查找同类型的其他源作为替代）
                    final result = await notifier.autoChangeSource(
                      searchBook.type,
                    );
                    if (!mounted) return;
                    if (result != null) {
                      // 对应原项目 callBack?.changeTo(source, book, toc)
                      // 章节换源中 changeTo 迁移整本书到新源
                      final bookInfoNotifier = ref.read(
                        bookInfoViewModelProvider.notifier,
                      );
                      await bookInfoNotifier.changeToSource(
                        result.source,
                        result.book,
                        result.toc,
                      );
                      if (!mounted) return;
                      navigator.pop(true);
                    } else {
                      AppToast.showMessage(
                        AppI18n.t('no_same_type_source_available'),
                      );
                    }
                  }
                },
              ),
              const Divider(),
              // 好评（对应原项目 评分功能）
              ListTile(
                leading: Icon(
                  Icons.thumb_up,
                  color: bookScore > 0 ? Colors.red : null,
                ),
                title: Text('good_rating'.getString(context)),
                onTap: () {
                  Navigator.pop(context);
                  SourceConfig.setBookScore(
                    searchBook.origin,
                    searchBook.name,
                    searchBook.author,
                    1,
                  );
                  setState(() {});
                },
              ),
              // 差评
              ListTile(
                leading: Icon(
                  Icons.thumb_down,
                  color: bookScore < 0 ? Colors.blue : null,
                ),
                title: Text('bad_rating'.getString(context)),
                onTap: () {
                  Navigator.pop(context);
                  SourceConfig.setBookScore(
                    searchBook.origin,
                    searchBook.name,
                    searchBook.author,
                    -1,
                  );
                  setState(() {});
                },
              ),
              // 取消评分
              if (bookScore != 0)
                ListTile(
                  leading: const Icon(Icons.remove_circle_outline),
                  title: Text('cancel_rating'.getString(context)),
                  onTap: () {
                    Navigator.pop(context);
                    SourceConfig.setBookScore(
                      searchBook.origin,
                      searchBook.name,
                      searchBook.author,
                      0,
                    );
                    setState(() {});
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// 滚动到当前源（对应原项目 scrollToDurSource）
  void _scrollToCurrentSource(
    ChangeChapterSourceState state,
    List<SearchBook> displayResults,
  ) {
    final index = displayResults.indexWhere(
      (s) => s.origin == state.currentSourceUrl,
    );
    if (index < 0 || !_scrollController.hasClients) return;

    // 对齐原项目：scrollToPositionWithOffset(index, 60.dpToPx())
    // —— 瞬时、按序号，目标项顶部距视口顶部留 60 逻辑像素。
    // 原实现 `index * 72.0` 估算 + 300ms 动画，既不准也不符原项目。
    _listController.jumpToItem(
      index: index,
      scrollController: _scrollController,
      alignment: 0.0,
    );
    final pos = _scrollController.position;
    pos.jumpTo(
      (pos.pixels - 60.0).clamp(pos.minScrollExtent, pos.maxScrollExtent),
    );
  }

  /// 选择书源 -> 打开 TOC 面板（对应原项目 openToc）
  ///
  /// 原项目的核心交互流程：
  /// 1. 点击源 -> 弹出 TOC 面板（显示该源的章节列表）
  /// 2. 用户浏览章节列表 -> 点击目标章节
  /// 3. 获取该章节内容并替换
  Future<void> _onSelectSource(SearchBook searchBook) async {
    final notifier = ref.read(
      changeChapterSourceViewModelProvider(
        widget.bookUrl,
        widget.chapterIndex,
      ).notifier,
    );

    // 打开 TOC 面板（对应原项目 openToc）
    await notifier.openToc(searchBook);

    // TOC 面板打开后，滚动到当前章节位置附近（durChapterIndex - 5）
    // 对应原项目 binding.recyclerViewToc.scrollToPosition(tocAdapter.durChapterIndex - 5)
    final state = ref.read(
      changeChapterSourceViewModelProvider(widget.bookUrl, widget.chapterIndex),
    );
    if (state.tocVisible && state.tocList.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_tocScrollController.hasClients) return;
        final scrollToIndex = state.durChapterIndex - 5;
        if (scrollToIndex > 0) {
          // 估算每项高度 48.0，滚动到目标位置
          final offset = scrollToIndex * 48.0;
          final maxExtent = _tocScrollController.position.maxScrollExtent;
          _tocScrollController.jumpTo(offset.clamp(0.0, maxExtent));
        }
      });
    }
  }

  /// 点击 TOC 面板中的章节（对应原项目 clickChapter）
  ///
  /// 获取该章节内容并替换
  Future<void> _onTocChapterClick(
    BookChapter bookChapter,
    ChangeChapterSourceState state,
  ) async {
    final notifier = ref.read(
      changeChapterSourceViewModelProvider(
        widget.bookUrl,
        widget.chapterIndex,
      ).notifier,
    );

    // 获取下一章节的 URL
    final nextChapterUrl = _getNextChapterUrlFromToc(
      state.tocList,
      bookChapter.index,
    );

    try {
      // 获取章节内容（对应原项目 viewModel.getContent）
      final content = await notifier.clickChapter(bookChapter, nextChapterUrl);

      if (!mounted) return;

      if (content != null && content.isNotEmpty) {
        // 替换内容（对应原项目 contentSuccess）
        await notifier.replaceContent(content);

        if (!mounted) return;
        Navigator.pop(context); // 关闭换源对话框

        // 通知阅读器更新内容（对应原项目 callBack?.replaceContent(it)）
        widget.onContentReplaced?.call(content);

        AppToast.showMessage('change_source_success'.getString(context));
      } else {
        // 获取内容失败
        notifier.hideToc();
        if (!mounted) return;
        AppToast.showMessage(AppI18n.t('cannot_get_content'));
      }
    } catch (e) {
      // 获取内容出错（对应原项目 error: { msg -> ... toastOnUi(msg) }）
      notifier.hideToc();
      if (!mounted) return;
      AppToast.showMessage(I18nFmt.changeSourceFailedArg(e));
    }
  }

  /// 从 TOC 列表获取下一章节 URL（对应原项目 clickChapter 中的 nextChapterUrl）
  String? _getNextChapterUrlFromToc(
    List<BookChapter> tocList,
    int currentIndex,
  ) {
    if (currentIndex + 1 < tocList.length) {
      return tocList[currentIndex + 1].url;
    }
    return null;
  }
}
