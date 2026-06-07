import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/constants/event_bus.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/book.dart';
import 'package:legado_flutter/data/entities/search_book.dart';
import 'package:legado_flutter/helpers/config/app_config.dart';
import 'package:legado_flutter/helpers/config/source_config.dart';
import 'package:legado_flutter/models/web_book/web_book.dart';
import 'package:legado_flutter/ui/book/source/edit/book_source_edit_activity.dart';
import 'package:legado_flutter/ui/widget/dialog/wait_dialog.dart';
import 'change_source_adapter.dart';
import 'change_source_view_model.dart';
import '../info/book_info_view_model.dart';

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
  bool _checkAuthor = true; // 是否检查作者
  bool _loadInfo = false; // 是否加载详情
  bool _loadToc = false; // 是否加载目录
  bool _loadWordCount = true; // 是否加载字数

  /// EventBus 取消订阅函数列表
  final List<void Function()> _eventUnsubscribes = [];

  @override
  void initState() {
    super.initState();
    _searchController.text = widget.currentBook.name;
    // 从配置加载选项（对应原项目 initMenu Line 130-142）
    _checkAuthor = AppConfig().changeSourceCheckAuthor;
    _loadInfo = AppConfig().changeSourceLoadInfo;
    _loadToc = AppConfig().changeSourceLoadToc;
    _loadWordCount = AppConfig().changeSourceLoadWordCount;

    // 自动开始搜索
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startSearch();
      _registerEventListeners();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    for (final unsubscribe in _eventUnsubscribes) {
      unsubscribe();
    }
    _eventUnsubscribes.clear();
    // 对应原项目 onDestroy: 清除 searchFinishCallback
    ref.read(changeSourceViewModelProvider.notifier).searchFinishCallback = null;
    super.dispose();
  }

  /// 注册 EventBus 事件监听（对应原项目 observeLiveBus）
  void _registerEventListeners() {
    // 监听 SOURCE_CHANGED 事件（对应原项目 observeEvent(EventBus.SOURCE_CHANGED)）
    _eventUnsubscribes.add(
      observeEvent(EventBus.sourceChanged, (_) {
        if (!mounted) return;
        // 刷新列表中的当前源标记（对应原项目 adapter.notifyItemRangeChanged）
        ref.read(changeSourceViewModelProvider.notifier).refreshCurrentSource();
      }),
    );
  }

  /// 滚动到当前源（对应原项目 scrollToDurSource）
  void _scrollToCurrentSource() {
    final state = ref.read(changeSourceViewModelProvider);
    final index = state.searchResults.indexWhere(
      (s) => s.origin == widget.currentBook.origin,
    );
    if (index >= 0 && _scrollController.hasClients) {
      // 滚动到当前源位置（对应原项目 scrollToPositionWithOffset）
      final offset = index * 72.0; // 估算每项高度
      _scrollController.animateTo(
        offset,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  /// 开始搜索（对应原项目 startSearch）
  Future<void> _startSearch() async {
    if (_searchController.text.isEmpty) return;

    final notifier = ref.read(changeSourceViewModelProvider.notifier);

    // 设置搜索完成回调（对应原项目 searchFinishCallback）
    notifier.searchFinishCallback = (isEmpty) {
      if (!mounted) return;
      // 搜索结果为空时提示切换分组（对应原项目 searchFinishCallback Line 81-96）
      if (isEmpty) {
        final searchGroup = AppConfig.instance.searchGroup;
        if (searchGroup.isNotEmpty) {
          showDialog(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('搜索结果为空'),
              content: Text('$searchGroup分组搜索结果为空,是否切换到全部分组'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('取消'),
                ),
                TextButton(
                  onPressed: () {
                    Navigator.pop(context);
                    notifier.changeToAllGroup();
                  },
                  child: const Text('确定'),
                ),
              ],
            ),
          );
        }
      }
    };

    // 初始化并搜索
    await notifier.init(widget.currentBook.bookUrl);
  }

  /// 选择书源并换源（对应原项目 changeTo）
  Future<void> _selectSource(SearchBook searchBook) async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    // 显示 WaitDialog（对应原项目 waitDialog.setText(R.string.load_toc); waitDialog.show()）
    showWaitDialog(context, message: '加载目录中...');

    try {
      // 获取书源
      final bookSource = await appDb.bookSourceDao.getBookSource(
        searchBook.origin,
      );
      if (bookSource == null) {
        if (mounted) {
          hideWaitDialog(context);
          messenger.showSnackBar(
            const SnackBar(content: Text('书源不存在')),
          );
        }
        return;
      }

      // 获取书籍详细信息
      final book = searchBook.toBook();
      final updatedBook = await WebBook.getBookInfoAwait(bookSource, book);

      // 获取章节列表
      final chapterList = await WebBook.getChapterListAwait(
        bookSource,
        updatedBook,
      );

      if (mounted) {
        hideWaitDialog(context);

        // 调用换源
        final bookInfoNotifier = ref.read(bookInfoProvider.notifier);
        await bookInfoNotifier.changeToSource(bookSource, updatedBook, chapterList);

        if (!mounted) return;

        // 关闭对话框
        navigator.pop(true);

        messenger.showSnackBar(
          const SnackBar(content: Text('换源成功')),
        );
      }
    } catch (e) {
      if (mounted) {
        hideWaitDialog(context);
        messenger.showSnackBar(
          SnackBar(content: Text('换源失败: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(changeSourceViewModelProvider);
    final notifier = ref.read(changeSourceViewModelProvider.notifier);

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
                      CheckedPopupMenuItem(
                        value: 'check_author',
                        checked: _checkAuthor,
                        child: const Text('检查作者'),
                      ),
                      // 加载字数（对应原项目 menu_load_word_count）
                      CheckedPopupMenuItem(
                        value: 'load_word_count',
                        checked: _loadWordCount,
                        child: const Text('加载字数'),
                      ),
                      // 加载详情（对应原项目 menu_load_info）
                      CheckedPopupMenuItem(
                        value: 'load_info',
                        checked: _loadInfo,
                        child: const Text('加载详情'),
                      ),
                      // 加载目录（对应原项目 menu_load_toc）
                      CheckedPopupMenuItem(
                        value: 'load_toc',
                        checked: _loadToc,
                        child: const Text('加载目录'),
                      ),
                      const PopupMenuDivider(),
                      // 分组筛选（对应原项目 menu_group）
                      PopupMenuItem<String>(
                        value: 'group',
                        child: Row(
                          children: [
                            const Text('分组'),
                            const SizedBox(width: 8),
                            Text(
                              state.selectedGroup.isEmpty
                                  ? '全部'
                                  : '(${state.selectedGroup})',
                              style: TextStyle(
                                fontSize: 12,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      // 书源管理（对应原项目 menu_source_manage）
                      const PopupMenuItem(
                        value: 'source_manage',
                        child: Text('书源管理'),
                      ),
                      // 刷新列表（对应原项目 menu_refresh_list）
                      const PopupMenuItem(
                        value: 'refresh_list',
                        child: Text('刷新列表'),
                      ),
                      const PopupMenuDivider(),
                      // 关闭（对应原项目 menu_close）
                      const PopupMenuItem(
                        value: 'close',
                        child: Text('关闭'),
                      ),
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
                        hintText: '搜索书名或筛选结果',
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
                          _startSearch();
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
                    label: const Text('搜索'),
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
                          : '找到 ${state.searchResults.length} 个结果',
                      style: Theme.of(context).textTheme.bodySmall,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (state.isLoading)
                    SizedBox(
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
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: InkWell(
                  onTap: () {
                    // 点击滚动到当前源（对应原项目 scrollToDurSource）
                    _scrollToCurrentSource();
                  },
                  child: Text(
                    '当前: ${widget.currentBook.originName}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ),
              ),

            const Divider(),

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
                            child: const Text('重试'),
                          ),
                        ],
                      ),
                    )
                  : state.searchResults.isEmpty
                  ? const Center(child: Text('暂无搜索结果'))
                  : ListView.builder(
                      controller: _scrollController,
                      itemCount: state.searchResults.length,
                      itemBuilder: (context, index) {
                        final searchBook = state.searchResults[index];
                        final isChecked = searchBook.origin == widget.currentBook.origin;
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
        _startSearch();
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
      case 'group':
        _showGroupMenu();
        break;
      case 'source_manage':
        Navigator.of(context).pushNamed('/book/source/manage');
        break;
      case 'refresh_list':
        _startSearch();
        break;
      case 'close':
        Navigator.pop(context);
        break;
    }
  }

  /// 显示分组筛选菜单（对应原项目 upGroupMenu）
  void _showGroupMenu() {
    final state = ref.read(changeSourceViewModelProvider);
    final notifier = ref.read(changeSourceViewModelProvider.notifier);

    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 全部书源（对应原项目 R.string.all_source）
            ListTile(
              leading: Radio<String>(
                value: '',
                groupValue: state.selectedGroup,
                onChanged: (value) {
                  Navigator.pop(context);
                  if (value != null) {
                    notifier.changeToAllGroup();
                  }
                },
              ),
              title: const Text('全部书源'),
              onTap: () {
                Navigator.pop(context);
                notifier.changeToAllGroup();
              },
            ),
            // 分组列表（对应原项目 groups.forEach）
            ...state.groups.map((group) => ListTile(
              leading: Radio<String>(
                value: group,
                groupValue: state.selectedGroup,
                onChanged: (value) {
                  Navigator.pop(context);
                  if (value != null) {
                    notifier.changeGroup(group);
                  }
                },
              ),
              title: Text(group),
              onTap: () {
                Navigator.pop(context);
                notifier.changeGroup(group);
              },
            )),
          ],
        ),
      ),
    );
  }

  /// 长按菜单（对应原项目 ChangeBookSourceAdapter 长按菜单）
  ///
  /// 添加禁用/删除书源选项（对应原项目 disableSource / deleteSource）
  void _showLongPressMenu(SearchBook searchBook) {
    final notifier = ref.read(changeSourceViewModelProvider.notifier);
    final bookScore = SourceConfig.getBookScore(
      searchBook.origin,
      searchBook.name,
      searchBook.author,
    );

    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 置顶（对应原项目 topSource）
            ListTile(
              leading: const Icon(Icons.arrow_upward),
              title: const Text('置顶'),
              onTap: () {
                Navigator.pop(context);
                notifier.topSource(searchBook);
              },
            ),
            // 置底（对应原项目 bottomSource）
            ListTile(
              leading: const Icon(Icons.arrow_downward),
              title: const Text('置底'),
              onTap: () {
                Navigator.pop(context);
                notifier.bottomSource(searchBook);
              },
            ),
            const Divider(),
            // 好评（对应原项目 setBookScore 1）
            ListTile(
              leading: Icon(
                Icons.thumb_up,
                color: bookScore > 0 ? Colors.red : null,
              ),
              title: const Text('好评'),
              onTap: () {
                Navigator.pop(context);
                notifier.setBookScore(searchBook, 1);
              },
            ),
            // 差评（对应原项目 setBookScore -1）
            ListTile(
              leading: Icon(
                Icons.thumb_down,
                color: bookScore < 0 ? Colors.blue : null,
              ),
              title: const Text('差评'),
              onTap: () {
                Navigator.pop(context);
                notifier.setBookScore(searchBook, -1);
              },
            ),
            // 取消评分（对应原项目 setBookScore 0）
            if (bookScore != 0)
              ListTile(
                leading: const Icon(Icons.remove_circle_outline),
                title: const Text('取消评分'),
                onTap: () {
                  Navigator.pop(context);
                  notifier.setBookScore(searchBook, 0);
                },
              ),
            const Divider(),
            // 禁用书源（对应原项目 disableSource）
            ListTile(
              leading: const Icon(Icons.block),
              title: const Text('禁用书源'),
              onTap: () {
                Navigator.pop(context);
                notifier.disableSource(searchBook);
              },
            ),
            // 删除书源（对应原项目 deleteSource / del）
            ListTile(
              leading: Icon(
                Icons.delete,
                color: Theme.of(context).colorScheme.error,
              ),
              title: Text(
                '删除书源',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
              onTap: () async {
                Navigator.pop(context);
                // 确认删除
                final confirmed = await showDialog<bool>(
                  context: this.context,
                  builder: (context) => AlertDialog(
                    title: const Text('确认删除'),
                    content: Text('确定要删除书源"${searchBook.originName}"吗？'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('取消'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(context, true),
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.red,
                        ),
                        child: const Text('删除'),
                      ),
                    ],
                  ),
                );
                if (confirmed == true) {
                  notifier.deleteSource(searchBook);
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}
