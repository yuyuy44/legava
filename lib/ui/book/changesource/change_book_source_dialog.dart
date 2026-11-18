import 'package:legava/generated/i18n_keys.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:legava/ui/widget/empty_view.dart'; // EmptyView（统一空态）
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:super_sliver_list/super_sliver_list.dart';
import 'package:legava/constants/app_log.dart';
import 'package:legava/constants/event_bus.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/search_book.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/config/source_config.dart';
import 'package:legava/ui/book/source/edit/book_source_edit_activity.dart';
import 'package:legava/ui/widget/dialog/wait_dialog.dart';
import 'package:legava/ui/widget/popup_action.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/utils/color_utils.dart';

import '../info/book_info_view_model.dart';
import 'change_source_adapter.dart';
import 'change_source_view_model.dart';

/// 换源对话框 - 对应原 Android 项目的 ChangeBookSourceDialog
class ChangeSourceDialog extends ConsumerStatefulWidget {
  final Book currentBook;

  const ChangeSourceDialog({super.key, required this.currentBook});

  @override
  ConsumerState<ChangeSourceDialog> createState() => _ChangeSourceDialogState();
}

class _ChangeSourceDialogState extends ConsumerState<ChangeSourceDialog> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  /// 按序号定位用（对应原项目 LinearLayoutManager.scrollToPositionWithOffset）
  final ListController _listController = ListController();
  bool _checkAuthor = true; // 是否检查作者
  bool _loadInfo = false; // 是否加载详情
  bool _loadToc = false; // 是否加载目录
  bool _loadWordCount = true; // 是否加载字数
  bool _sortRespondTime = false; // 按响应时间排序
  bool _pinCurrentSource = false; // 当前书源固定首项

  /// 换源操作是否已取消（对应原项目 coroutine.cancel()）
  bool _changeSourceCancelled = false;

  /// 上一次搜索结果列表的第一项 bookUrl（用于检测新项插入到顶部）
  String? _previousFirstBookUrl;

  /// EventBus 取消订阅函数列表
  final List<void Function()> _eventUnsubscribes = [];

  /// 保存 ChangeSourceViewModel 引用，用于 dispose 中安全访问
  /// （对应 Riverpod 规范：dispose 中不可使用 ref）
  ChangeSourceViewModel? _changeSourceNotifier;

  @override
  void initState() {
    super.initState();
    // 在 initState 中保存 notifier 引用，dispose 中不可使用 ref
    _changeSourceNotifier = ref.read(
      changeSourceViewModelProvider(widget.currentBook.bookUrl).notifier,
    );
    _searchController.text = widget.currentBook.name;
    // 从配置加载选项（对应原项目 initMenu Line 130-142）
    _checkAuthor = AppConfig().changeSourceCheckAuthor;
    _loadInfo = AppConfig().changeSourceLoadInfo;
    _loadToc = AppConfig().changeSourceLoadToc;
    _loadWordCount = AppConfig().changeSourceLoadWordCount;
    _sortRespondTime = AppConfig().changeSourceSortRespondTime;
    _pinCurrentSource = AppConfig().changeSourcePinCurrentSource;

    // 自动开始搜索
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_startSearch());
      _registerEventListeners();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _listController.dispose(); // ListController 继承 ChangeNotifier，需释放
    _scrollController.dispose();
    for (final unsubscribe in _eventUnsubscribes) {
      unsubscribe();
    }
    _eventUnsubscribes.clear();
    // 对应原项目 onDestroy: 清除 searchFinishCallback
    // 使用 initState 中保存的引用，避免 dispose 中使用 ref（Riverpod 规范）
    _changeSourceNotifier?.searchFinishCallback = null;
    super.dispose();
  }

  /// 注册 EventBus 事件监听（对应原项目 observeLiveBus）
  void _registerEventListeners() {
    // 监听 SOURCE_CHANGED 事件（对应原项目 observeEvent(EventBus.SOURCE_CHANGED)）
    _eventUnsubscribes.add(
      observeEvent(EventBus.sourceChanged, (_) {
        if (!mounted) return;
        // 刷新列表中的当前源标记（对应原项目 adapter.notifyItemRangeChanged）
        ref
            .read(
              changeSourceViewModelProvider(widget.currentBook.bookUrl)
                  .notifier,
            )
            .refreshCurrentSource();
      }),
    );
  }

  /// 滚动到当前源（对应原项目 scrollToDurSource）
  void _scrollToCurrentSource() {
    final state = ref.read(
      changeSourceViewModelProvider(widget.currentBook.bookUrl),
    );
    final index = state.searchResults.indexWhere(
      (s) => s.origin == widget.currentBook.origin,
    );
    if (index < 0 || !_scrollController.hasClients) return;

    // 对齐原项目 scrollToDurSource()：
    // (layoutManager as LinearLayoutManager).scrollToPositionWithOffset(index, 60.dpToPx())
    // —— 瞬时、按序号定位，且目标项顶部距视口顶部留 60 逻辑像素。
    // 原实现用 `index * 72.0` 估算像素并加 300ms 动画，既不准也不符合原项目。
    _listController.jumpToItem(
      index: index,
      scrollController: _scrollController,
      alignment: 0.0,
    );
    // jumpToItem(alignment: 0) 使项顶部贴齐视口顶部；再上移 60 还原原项目的偏移
    final pos = _scrollController.position;
    pos.jumpTo(
      (pos.pixels - 60.0).clamp(pos.minScrollExtent, pos.maxScrollExtent),
    );
  }

  /// 开始搜索（对应原项目 startSearch）
  Future<void> _startSearch() async {
    if (_searchController.text.isEmpty) return;

    final notifier = ref.read(
      changeSourceViewModelProvider(widget.currentBook.bookUrl).notifier,
    );

    // 设置搜索完成回调（对应原项目 searchFinishCallback）
    notifier.searchFinishCallback = (isEmpty) {
      if (!mounted) return;
      // 搜索结果为空时提示切换分组（对应原项目 searchFinishCallback Line 81-96）
      if (isEmpty) {
        final searchGroup = AppConfig.instance.searchGroup;
        if (searchGroup.isNotEmpty) {
          unawaited(
            showDialog(
              context: context,
              builder: (context) => AlertDialog(
                title: Text('search_result_empty'.getString(context)),
                content: Text(
                  I18nFmt.searchEmptySwitchAllGroup(searchGroup,),
                ),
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

    // 初始化并搜索
    await notifier.init();
  }

  /// 选择书源并换源（对应原项目 changeTo L329-348）
  ///
  /// 检查书籍类型，不同类型时显示确认对话框
  Future<void> _selectSource(SearchBook searchBook) async {
    // 获取当前书籍的 type（对应原项目 callBack?.oldBook?.type ?: 0）
    final oldBookType = widget.currentBook.type;

    // 检查 searchBook 的类型是否相同（对应原项目 sameBookTypeLocal(oldBookType)）
    if (searchBook.sameBookTypeLocal(oldBookType)) {
      // 同类型，直接换源
      await _changeSource(searchBook);
    } else {
      // 不同类型，显示确认对话框（对应原项目 alert(titleResource = R.string.book_type_different, ...)）
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('book_type_different'.getString(context)),
          content: Text('soure_change_source'.getString(context)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text('cancel'.getString(context)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text('confirm'.getString(context)),
            ),
          ],
        ),
      );
      if (confirmed == true && mounted) {
        await _changeSource(searchBook);
      }
    }
  }

  /// 执行换源操作（对应原项目 changeSource L388-403）
  ///
  /// 显示等待对话框，获取目录，调用换源回调。
  /// 支持取消操作（对应原项目 waitDialog.setOnCancelListener { coroutine.cancel() }）
  Future<void> _changeSource(SearchBook searchBook) async {
    _changeSourceCancelled = false;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final viewModel = ref.read(
      changeSourceViewModelProvider(widget.currentBook.bookUrl).notifier,
    );

    // 显示 WaitDialog（对应原项目 waitDialog.setText(R.string.load_toc); waitDialog.show()）
    unawaited(
      showWaitDialog(
        context,
        message: AppI18n.t('loading_toc'),
        onCancel: () {
          // 对应原项目 waitDialog.setOnCancelListener { coroutine.cancel() }
          _changeSourceCancelled = true;
        },
      ),
    );

    try {
      // 优先使用缓存中的 Book（对应原项目 viewModel.bookMap[searchBook.primaryStr()] ?: searchBook.toBook()）
      final book =
          viewModel.bookMap[searchBook.primaryStr()] ?? searchBook.toBook();

      // 获取目录（对应原项目 viewModel.getToc(book, onSuccess, onError)）
      final result = await viewModel.getToc(book);

      // 检查是否已取消（对应原项目 coroutine.cancel() 后操作被中止）
      if (_changeSourceCancelled) return;
      if (!mounted) return;

      // 关闭 WaitDialog（对应原项目 waitDialog.dismiss()）
      hideWaitDialog(context);

      if (result.isSuccess && result.data != null) {
        final toc = result.data!.first;
        final source = result.data!.second;

        // 调用换源（对应原项目 callBack?.changeTo(source, book, toc)）
        final bookInfoNotifier = ref.read(bookInfoViewModelProvider.notifier);
        await bookInfoNotifier.changeToSource(source, book, toc);

        if (!mounted) return;

        // 关闭对话框（对应原项目 onSuccess?.invoke() -> dismissAllowingStateLoss()）
        navigator.pop(true);

        messenger.showSnackBar(
          SnackBar(content: Text('change_source_success'.getString(context))),
        );
      } else {
        // 获取目录失败（对应原项目 AppLog.put("换源获取目录出错\n$it", it, true)）
        AppLog().put('换源获取目录出错\n${result.error}', error: result.error);
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              I18nFmt.changeSourceFailedArg(result.error),
            ),
          ),
        );
      }
    } catch (e) {
      if (_changeSourceCancelled) return;
      if (!mounted) return;
      hideWaitDialog(context);
      AppLog().put('换源获取目录出错\n$e', error: e);
      messenger.showSnackBar(
        SnackBar(
          content: Text(I18nFmt.changeSourceFailedArg(e)),
        ),
      );
    }
  }

  /// 搜索结果变化时自动滚动到顶部
  /// （对应原项目 AdapterDataObserver.onItemRangeInserted / onItemRangeMoved L144-160）
  void _onSearchResultsChanged(
    List<SearchBook> previous,
    List<SearchBook> next,
  ) {
    if (!_scrollController.hasClients) return;

    final wasEmpty = previous.isEmpty;
    final isNotEmpty = next.isNotEmpty;

    // 情况1: 列表从空变为非空
    // （对应原项目 onItemRangeInserted positionStart == 0）
    if (wasEmpty && isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrollController.hasClients) {
          _scrollController.jumpTo(0);
        }
      });
      _previousFirstBookUrl = next.first.bookUrl;
      return;
    }

    // 情况2: 新项被插入到顶部
    // （对应原项目 onItemRangeMoved toPosition == 0）
    if (isNotEmpty) {
      final newFirstBookUrl = next.first.bookUrl;
      if (newFirstBookUrl != _previousFirstBookUrl) {
        // 检查新顶部项是否是新插入的（之前不在列表中）
        final wasInList = previous.any((s) => s.bookUrl == newFirstBookUrl);
        if (!wasInList) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (_scrollController.hasClients) {
              _scrollController.jumpTo(0);
            }
          });
        }
      }
      _previousFirstBookUrl = newFirstBookUrl;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(
      changeSourceViewModelProvider(widget.currentBook.bookUrl),
    );
    final notifier = ref.read(
      changeSourceViewModelProvider(widget.currentBook.bookUrl).notifier,
    );

    // 监听搜索结果变化，自动滚动到顶部
    // （对应原项目 initRecyclerView 中注册 AdapterDataObserver L144-160）
    ref.listen(
      changeSourceViewModelProvider(widget.currentBook.bookUrl)
          .select((s) => s.searchResults),
      (previous, next) {
        _onSearchResultsChanged(previous ?? [], next);
      },
    );

    return Dialog(
      child: SizedBox(
        width: MediaQuery.of(context).size.width * 0.9,
        height: MediaQuery.of(context).size.height * 0.8,
        child: Column(
          children: [
            // 标题栏（对应原项目 toolBar）
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primaryContainer,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(12),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.currentBook.name,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        Text(
                          widget.currentBook.author,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                  // 开始/停止搜索按钮（对应原项目 menu_start_stop）
                  IconButton(
                    icon: Icon(state.isLoading ? Icons.stop : Icons.refresh),
                    onPressed: () => notifier.startOrStopSearch(),
                  ),
                  // 菜单按钮（对应原项目 toolBar menu）
                  PopupMenuButton<String>(
                    onSelected: (value) => _handleMenuAction(value),
                    itemBuilder: (context) => [
                      // 检查作者（对应原项目 menu_check_author）
                      AccentCheckedPopupMenuItem<String>(
                        value: 'check_author',
                        checked: _checkAuthor,
                        label: 'checkAuthor'.getString(context),
                      ),
                      // 加载字数（对应原项目 menu_load_word_count）
                      AccentCheckedPopupMenuItem<String>(
                        value: 'load_word_count',
                        checked: _loadWordCount,
                        label: 'load_word_count'.getString(context),
                      ),
                      // 加载详情（对应原项目 menu_load_info）
                      AccentCheckedPopupMenuItem<String>(
                        value: 'load_info',
                        checked: _loadInfo,
                        label: 'load_info'.getString(context),
                      ),
                      // 加载目录（对应原项目 menu_load_toc）
                      AccentCheckedPopupMenuItem<String>(
                        value: 'load_toc',
                        checked: _loadToc,
                        label: 'load_toc'.getString(context),
                      ),
                      // 按响应时间排序（对应上游 changeSourceSortRespondTime）
                      AccentCheckedPopupMenuItem<String>(
                        value: 'sort_respond_time',
                        checked: _sortRespondTime,
                        label: 'sort_respond_time'.getString(context),
                      ),
                      // 当前书源固定首项（对应上游 pinCurrentSource）
                      AccentCheckedPopupMenuItem<String>(
                        value: 'pin_current_source',
                        checked: _pinCurrentSource,
                        label: 'pin_current_source'.getString(context),
                      ),
                      // 字数过滤设置（对应上游字数过滤模式与上下限）
                      PopupMenuItem<String>(
                        value: 'word_count_filter',
                        child: Text('word_count_filter'.getString(context)),
                      ),
                      const PopupMenuDivider(),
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
                      const PopupMenuDivider(),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),

            // 搜索栏（对应原项目 initSearchView）
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      decoration: InputDecoration(
                        hintText: 'search_book_or_filter'.getString(context),
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear),
                                onPressed: () {
                                  _searchController.clear();
                                  // 清除筛选（对应原项目 searchView.onClose）
                                  notifier.screen('');
                                },
                              )
                            : null,
                        border: const OutlineInputBorder(),
                      ),
                      onSubmitted: (value) {
                        // 提交搜索关键词时，如果与书名不同则重新搜索
                        if (value != widget.currentBook.name) {
                          unawaited(_startSearch());
                        }
                      },
                      onChanged: (value) {
                        // 实时筛选搜索结果（对应原项目 onQueryTextChange -> viewModel.screen）
                        notifier.screen(value);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: state.isLoading ? null : _startSearch,
                    icon: const Icon(Icons.search),
                    label: Text('search'.getString(context)),
                  ),
                ],
              ),
            ),

            // 进度和结果统计（对应原项目 changeSourceProgress + tvDur）
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  // 搜索进度文本（对应原项目 "找到X 已搜索Y/总数Z 当前W"）
                  Expanded(
                    child: Text(
                      state.progressText.isNotEmpty
                          ? state.progressText
                          : I18nFmt.foundResultCountArg(state.searchResults.length,),
                      style: Theme.of(context).textTheme.bodySmall,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (state.isLoading)
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                ],
              ),
            ),
            // 当前源标记（对应原项目 tvDur）
            if (widget.currentBook.originName.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                child: InkWell(
                  onTap: () {
                    // 点击滚动到当前源（对应原项目 scrollToDurSource）
                    _scrollToCurrentSource();
                  },
                  child: Text(
                    I18nFmt.currentArg(widget.currentBook.originName,),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: ColorUtils.getPrimaryTextColor(
                        Theme.of(context).brightness == Brightness.light,
                      ),
                    ),
                  ),
                ),
              ),

            const Divider(),

            // 顶部/底部快速滚动（对应上游 ivTop / ivBottom）
            if (state.searchResults.isNotEmpty)
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  IconButton(
                    icon: const Icon(Icons.vertical_align_top, size: 20),
                    tooltip: 'to_top'.getString(context),
                    onPressed: () {
                      if (_scrollController.hasClients) {
                        _scrollController.animateTo(
                          0,
                          duration: const Duration(milliseconds: 200),
                          curve: Curves.easeOut,
                        );
                      }
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.vertical_align_bottom, size: 20),
                    tooltip: 'to_bottom'.getString(context),
                    onPressed: () {
                      if (_scrollController.hasClients) {
                        _scrollController.animateTo(
                          _scrollController.position.maxScrollExtent,
                          duration: const Duration(milliseconds: 200),
                          curve: Curves.easeOut,
                        );
                      }
                    },
                  ),
                ],
              ),

            // 搜索结果列表
            Expanded(
              child: state.isLoading && state.searchResults.isEmpty
                  ? const Center(child: CircularProgressIndicator())
                  : state.error != null
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.error_outline,
                            size: 48,
                            color: Theme.of(context).colorScheme.error,
                          ),
                          const SizedBox(height: 16),
                          Text(state.error!),
                          const SizedBox(height: 16),
                          ElevatedButton(
                            onPressed: _startSearch,
                            child: Text('retry'.getString(context)),
                          ),
                        ],
                      ),
                    )
                  : state.searchResults.isEmpty
                  ? EmptyView(text: 'no_search_results'.getString(context))
                  : SuperListView.builder(
                      listController: _listController,
                      controller: _scrollController,
                      itemCount: state.searchResults.length,
                      itemBuilder: (context, index) {
                        final searchBook = state.searchResults[index];
                        final isChecked =
                            searchBook.origin == widget.currentBook.origin;
                        final bookScore = SourceConfig.getBookScore(
                          searchBook.origin,
                          searchBook.name,
                          searchBook.author,
                        );

                        return ChangeSourceAdapter(
                          searchBook: searchBook,
                          isChecked: isChecked,
                          bookScore: bookScore,
                          onTap: () => _selectSource(searchBook),
                          onLongPress: () => _showLongPressMenu(searchBook),
                          onSetScore: (score) {
                            notifier.setBookScore(searchBook, score);
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  /// 处理菜单操作（对应原项目 onMenuItemClick）
  void _handleMenuAction(String action) {
    switch (action) {
      case 'check_author':
        setState(() {
          _checkAuthor = !_checkAuthor;
        });
        AppConfig().changeSourceCheckAuthor = _checkAuthor;
        unawaited(_startSearch());
        break;
      case 'load_word_count':
        setState(() {
          _loadWordCount = !_loadWordCount;
        });
        AppConfig().changeSourceLoadWordCount = _loadWordCount;
        break;
      case 'load_info':
        setState(() {
          _loadInfo = !_loadInfo;
        });
        AppConfig().changeSourceLoadInfo = _loadInfo;
        break;
      case 'load_toc':
        setState(() {
          _loadToc = !_loadToc;
        });
        AppConfig().changeSourceLoadToc = _loadToc;
        break;
      case 'sort_respond_time':
        setState(() {
          _sortRespondTime = !_sortRespondTime;
        });
        AppConfig().changeSourceSortRespondTime = _sortRespondTime;
        // 重放排序（对应原项目切换后 currentResults() 重新下发）
        unawaited(_startSearch());
        break;
      case 'pin_current_source':
        setState(() {
          _pinCurrentSource = !_pinCurrentSource;
        });
        AppConfig().changeSourcePinCurrentSource = _pinCurrentSource;
        unawaited(_startSearch());
        break;
      case 'word_count_filter':
        unawaited(_showWordCountFilterDialog());
        break;
      case 'group':
        _showGroupMenu();
        break;
      case 'source_manage':
        Navigator.of(context).pushNamed('/book/source/manage');
        break;
      case 'refresh_list':
        unawaited(_startSearch());
        break;
    }
  }

  /// 字数过滤设置（对应上游字数过滤模式 + 上下限）
  ///
  /// 三种模式：关闭 / 绝对区间 / 相对当前书百分比区间。
  Future<void> _showWordCountFilterDialog() async {
    final config = AppConfig.instance;
    var mode = config.changeSourceWordCountFilterMode;
    final lowerController = TextEditingController(
      text: config.changeSourceWordCountFilterMin.toString(),
    );
    final upperController = TextEditingController(
      text: config.changeSourceWordCountFilterMax.toString(),
    );

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('word_count_filter'.getString(ctx)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RadioGroup<int>(
                groupValue: mode,
                onChanged: (value) {
                  if (value == null) return;
                  setDialogState(() => mode = value);
                },
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    RadioListTile<int>(
                      value: 0,
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text('filter_off'.getString(ctx)),
                    ),
                    RadioListTile<int>(
                      value: 1,
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text('filter_absolute'.getString(ctx)),
                    ),
                    RadioListTile<int>(
                      value: 2,
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text('filter_relative'.getString(ctx)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: lowerController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        isDense: true,
                        labelText: 'word_count_min'.getString(ctx),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: upperController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        isDense: true,
                        labelText: 'word_count_max'.getString(ctx),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('cancel'.getString(ctx)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text('confirm'.getString(ctx)),
            ),
          ],
        ),
      ),
    );

    if (result != true || !mounted) {
      lowerController.dispose();
      upperController.dispose();
      return;
    }
    config.changeSourceWordCountFilterMode = mode;
    config.changeSourceWordCountFilterMin =
        int.tryParse(lowerController.text.trim()) ?? 0;
    config.changeSourceWordCountFilterMax =
        int.tryParse(upperController.text.trim()) ?? 0;
    // 过滤要生效必须加载字数（对应上游 filterMode 依赖 changeSourceLoadWordCount）
    if (mode != 0 && !config.changeSourceLoadWordCount) {
      config.changeSourceLoadWordCount = true;
      setState(() => _loadWordCount = true);
    }
    unawaited(_startSearch());
  }

  /// 显示分组筛选菜单（对应原项目 upGroupMenu）
  void _showGroupMenu() {
    final state = ref.read(
      changeSourceViewModelProvider(widget.currentBook.bookUrl),
    );
    final notifier = ref.read(
      changeSourceViewModelProvider(widget.currentBook.bookUrl).notifier,
    );

    unawaited(
      showModalBottomSheet(
        context: context,
        builder: (context) => SafeArea(
          child: RadioGroup<String>(
            groupValue: state.selectedGroup,
            onChanged: (value) {
              Navigator.pop(context);
              if (value != null) {
                if (value.isEmpty) {
                  unawaited(notifier.changeToAllGroup());
                } else {
                  unawaited(notifier.changeGroup(value));
                }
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

  /// 长按菜单（对应原项目 change_source_item.xml PopupMenu）
  ///
  /// 包含：置顶、置底、编辑源、禁用源、删除源
  void _showLongPressMenu(SearchBook searchBook) {
    final notifier = ref.read(
      changeSourceViewModelProvider(widget.currentBook.bookUrl).notifier,
    );

    unawaited(
      showModalBottomSheet(
        context: context,
        builder: (context) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 置顶（对应原项目 topSource）
              ListTile(
                leading: const Icon(Icons.arrow_upward),
                title: Text('top'.getString(context)),
                onTap: () {
                  Navigator.pop(context);
                  unawaited(notifier.topSource(searchBook));
                },
              ),
              // 置底（对应原项目 bottomSource）
              ListTile(
                leading: const Icon(Icons.arrow_downward),
                title: Text('bottom'.getString(context)),
                onTap: () {
                  Navigator.pop(context);
                  unawaited(notifier.bottomSource(searchBook));
                },
              ),
              // 编辑源（对应原项目 editSource）
              ListTile(
                leading: const Icon(Icons.edit),
                title: Text('edit_source'.getString(context)),
                onTap: () async {
                  Navigator.pop(context);
                  // 对应原项目 editSourceResult 回调
                  final origin = await Navigator.of(this.context).push<String>(
                    MaterialPageRoute(
                      builder: (context) => BookSourceEditActivity(
                        bookSourceUrl: searchBook.origin,
                      ),
                    ),
                  );
                  // 编辑源后重新搜索该源（对应原项目 viewModel.startSearch(origin)）
                  if (origin != null && mounted) {
                    unawaited(
                      ref
                          .read(
                            changeSourceViewModelProvider(
                              widget.currentBook.bookUrl,
                            ).notifier,
                          )
                          .searchByOrigin(origin),
                    );
                  }
                },
              ),
              const Divider(),
              // 禁用书源（对应原项目 disableSource）
              ListTile(
                leading: const Icon(Icons.block),
                title: Text('disable_book_source'.getString(context)),
                onTap: () {
                  Navigator.pop(context);
                  unawaited(notifier.disableSource(searchBook));
                },
              ),
              // 删除书源（对应原项目 deleteSource / del）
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
                  final messenger = ScaffoldMessenger.of(context);
                  Navigator.pop(context);
                  // 确认删除
                  final confirmed = await showDialog<bool>(
                    context: this.context,
                    builder: (context) => AlertDialog(
                      title: Text('tip'.getString(context)),
                      content: Text(
                        I18nFmt.confirmDeleteArg(searchBook.originName,),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: Text('no'.getString(context)),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: Text('yes'.getString(context)),
                        ),
                      ],
                    ),
                  );
                  if (confirmed != true || !mounted) return;
                  // 对应原项目 ChangeBookSourceDialog.deleteSource Line 346-353:
                  // viewModel.del(searchBook)
                  // if (oldBookUrl == searchBook.bookUrl) {
                  //     viewModel.autoChangeSource(callBack?.oldBook?.type) { book, toc, source ->
                  //         callBack?.changeTo(source, book, toc)
                  //     }
                  // }
                  // 上游 changeSourceCompletion.success()：删除当前源时必须
                  // 等自动换源成功后才删，否则换源失败会连源带书一起丢。
                  final isCurrentSource =
                      widget.currentBook.bookUrl == searchBook.bookUrl;
                  if (!isCurrentSource) {
                    await notifier.deleteSource(searchBook);
                    if (!mounted) return;
                  }
                  // 删除的是当前正在使用的源时，先自动换源
                  if (isCurrentSource) {
                    // 提前捕获本地化字符串，避免 async 后使用 BuildContext
                    final noSourceMsg = 'no_available_same_type_source'
                        .getString(this.context);
                    final result = await notifier.autoChangeSource(
                      widget.currentBook.type,
                    );
                    if (!mounted) return;
                    if (result != null &&
                        result.isSuccess &&
                        result.data != null) {
                      final newBook = result.data!.first;
                      final toc = result.data!.second.first;
                      final source = result.data!.second.second;
                      // 对应原项目 callBack?.changeTo(source, book, toc)
                      final bookInfoNotifier = ref.read(
                        bookInfoViewModelProvider.notifier,
                      );
                      await bookInfoNotifier.changeToSource(
                        source,
                        newBook,
                        toc,
                      );
                      // 换源成功后才删旧源（对应上游 SourceChangeCompletion）
                      if (isCurrentSource) {
                        await notifier.deleteSource(searchBook);
                      }
                      if (!mounted) return;
                      navigator.pop(true);
                    } else {
                      messenger.showSnackBar(
                        SnackBar(content: Text(noSourceMsg)),
                      );
                    }
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
