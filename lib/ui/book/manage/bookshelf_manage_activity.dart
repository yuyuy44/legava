/// 书架管理界面 - 对应原 Android 项目的 BookshelfManageActivity.kt
library;

import 'package:legava/generated/i18n_keys.dart';
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:file_selector/file_selector.dart' as fs;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/constants/app_log.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/models/auto_task/auto_task.dart'; // AutoTask
import 'package:legava/models/auto_task/cron_schedule.dart'; // CronSchedule
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_group.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/helpers/book/book_extensions.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/config/local_config.dart';
import 'package:legava/ui/book/group/group_manage_dialog.dart';
import 'package:legava/ui/book/group/group_select_dialog.dart';
import 'package:legava/ui/main/bookshelf/bookshelf_view_model.dart';
import 'package:legava/ui/book/info/book_info_activity.dart';
import 'package:legava/ui/book/manage/book_adapter.dart';
import 'package:legava/ui/book/manage/bookshelf_manage_view_model.dart';
import 'package:legava/ui/book/manage/source_picker_dialog.dart';
import 'package:legava/ui/widget/dialog/wait_dialog.dart';
import 'package:legava/ui/widget/popup_action.dart'; // AccentCheckedPopupMenuItem
import 'package:legava/ui/widget/recycler/drag_select_touch_helper.dart'; // DragSelectReorderableListView
import 'package:legava/ui/widget/select_action_bar.dart';
import 'package:legava/ui/main/main_view_model.dart'; // mainViewModelProvider
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/utils/string_extensions.dart';

part 'bookshelf_manage_activity_parts.dart';

/// 书架管理（对应原项目 BookshelfManageActivity）
class BookshelfManageActivity extends ConsumerStatefulWidget {
  /// 分组 ID（对应原项目 intent.getLongExtra("groupId", -1)）
  final int groupId;

  const BookshelfManageActivity({super.key, this.groupId = -1});

  @override
  ConsumerState<BookshelfManageActivity> createState() =>
      _BookshelfManageActivityState();
}

class _BookshelfManageActivityState
    extends ConsumerState<BookshelfManageActivity> {
  static const int _groupRequestCode = 22;
  static const int _addToGroupRequestCode = 34;
  /// 批量移出分组（对应上游 removeToGroupRequestCode）
  static const int _removeFromGroupRequestCode = 35;
  static const int _itemGroupRequestCode = 12;

  final TextEditingController _searchController = TextEditingController();
  List<Book> _allBooks = [];
  List<BookGroup> _groupList = [];
  int _currentGroupId = -1;
  String _groupName = AppI18n.t('no_group_label');
  bool _canDrag = false;
  Book? _actionBook;
  // _displayBooks 过滤结果缓存（对应原项目 RecyclerView + DiffUtil 增量更新，
  // 仅在 _allBooks 引用变更或搜索关键词变化时重算，避免 build() 每次 O(N) 过滤）
  List<Book>? _displayCacheRef;
  List<Book>? _displayCacheValue;
  String _displayCacheKey = '\x00';

  StreamSubscription<List<Book>>? _booksSubscription;
  StreamSubscription<List<BookGroup>>? _groupsSubscription;

  @override
  void initState() {
    super.initState();
    _currentGroupId = widget.groupId;
    _searchController.addListener(_onSearchChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_initGroupName());
      _subscribeGroups();
      _subscribeBooks();
    });
  }

  @override
  void dispose() {
    unawaited(_booksSubscription?.cancel());
    unawaited(_groupsSubscription?.cancel());
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _initGroupName() async {
    if (_currentGroupId == -1) {
      if (!mounted) return;
      setState(() {
        _groupName = AppI18n.t('all');
      });
      return;
    }
    final group = await appDb.bookGroupDao.getByID(_currentGroupId);
    if (!mounted) return;
    setState(() {
      _groupName = group?.groupName ?? AppI18n.t('no_group_label');
    });
  }

  void _subscribeGroups() {
    _groupsSubscription = appDb.bookGroupDao.flowAll().listen(
      (groups) {
        if (!mounted) return;
        setState(() {
          _groupList = groups;
        });
      },
      onError: (e, st) {
        AppLog().put('书架管理界面获取分组数据失败\n$e\n$st', error: e);
      },
    );
  }

  void _subscribeBooks() {
    unawaited(_booksSubscription?.cancel());
    _booksSubscription = appDb.bookDao
        .flowByGroup(_currentGroupId)
        .listen(
          (list) async {
            final bookSort = await AppConfig.instance.getBookSortByGroupId(
              _currentGroupId,
            );
            final sorted = _sortBooks(list, bookSort);
            if (!mounted) return;
            setState(() {
              _allBooks = sorted;
              _canDrag = bookSort == 3;
            });
          },
          onError: (e, st) {
            AppLog().put('书架管理界面获取书籍列表失败\n$e\n$st', error: e);
          },
        );
  }

  List<Book> _sortBooks(List<Book> list, int bookSort) {
    final books = List<Book>.from(list);
    switch (bookSort) {
      case 1:
        books.sort(
          (a, b) => b.latestChapterTime.compareTo(a.latestChapterTime),
        );
        break;
      case 2:
        books.sort((a, b) => a.name.cnCompare(b.name));
        break;
      case 3:
        books.sort((a, b) => a.order.compareTo(b.order));
        break;
      case 4:
        books.sort(
          (a, b) => math
              .max(b.latestChapterTime, b.durChapterTime)
              .compareTo(math.max(a.latestChapterTime, a.durChapterTime)),
        );
        break;
      default:
        books.sort((a, b) => b.durChapterTime.compareTo(a.durChapterTime));
    }
    return books;
  }

  List<Book> get _displayBooks {
    final key = _searchController.text.trim();
    if (identical(_displayCacheRef, _allBooks) &&
        _displayCacheKey == key &&
        _displayCacheValue != null) {
      return _displayCacheValue!;
    }
    _displayCacheRef = _allBooks;
    _displayCacheKey = key;
    _displayCacheValue = key.isEmpty
        ? _allBooks
        : _allBooks.where((b) => b.contains(key)).toList();
    return _displayCacheValue!;
  }

  BookshelfManageViewModel get _vm =>
      ref.read(bookshelfManageViewModelProvider.notifier);

  List<Book> get _selectedBooks =>
      ref.watch(bookshelfManageViewModelProvider).selectedBooks;

  void _onSearchChanged() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final displayBooks = _displayBooks;

    ref.listen<BookshelfManageState>(bookshelfManageViewModelProvider, (
      prev,
      next,
    ) {
      if (next.isBatchChangingSource &&
          (prev == null || !prev.isBatchChangingSource)) {
        if (!mounted) return;
        unawaited(
          showWaitDialog(
            context,
            message: next.batchChangeSourceProcess.isEmpty
                ? AppI18n.t('batch_change_source_in_progress')
                : next.batchChangeSourceProcess,
            onCancel: () => _vm.cancelBatchChangeSource(),
          ),
        );
      } else if (!next.isBatchChangingSource &&
          prev != null &&
          prev.isBatchChangingSource) {
        if (mounted) {
          hideWaitDialog(context);
        }
      } else if (next.isBatchChangingSource &&
          next.batchChangeSourceProcess != prev?.batchChangeSourceProcess) {
        if (mounted) {
          hideWaitDialog(context);
          unawaited(
            showWaitDialog(
              context,
              message: next.batchChangeSourceProcess,
              onCancel: () => _vm.cancelBatchChangeSource(),
            ),
          );
        }
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: Text(I18nFmt.screenArg(_groupName)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              controller: _searchController,
              // 该搜索框在 AppBar.bottom 上（背景 = primaryColor）；
              // 文字必须按 primaryColor 取色，用默认的 bodyLarge
              // （按页面背景取色）会得到深色文字，压在深色 AppBar 上看不清。
              style: TextStyle(
                color: Theme.of(context).appBarTheme.foregroundColor,
              ),
              decoration: InputDecoration(
                hintText: 'search_book'.getString(context),
                hintStyle: TextStyle(
                  color: Theme.of(context).appBarTheme.foregroundColor
                      ?.withValues(alpha: 0.7),
                ),
                prefixIcon: Icon(
                  Icons.search,
                  color: Theme.of(context).appBarTheme.foregroundColor,
                ),
                isDense: true,
                border: const UnderlineInputBorder(),
                enabledBorder: const UnderlineInputBorder(),
                focusedBorder: const UnderlineInputBorder(),
              ),
              onSubmitted: (_) {},
              textInputAction: TextInputAction.search,
            ),
          ),
        ),
        actions: [
          // 对应原项目 menu_book_group：ic_groups 图标按钮，带 SubMenu（分组管理 + 动态分组列表）
          PopupMenuButton<String>(
            icon: const Icon(Icons.group),
            tooltip: 'switch_group'.getString(context),
            onSelected: (value) {
              if (value == 'group_manage') {
                unawaited(GroupManageDialog.show(context));
              } else {
                unawaited(_switchGroup(value));
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem<String>(
                value: 'group_manage',
                child: Text('group_manage'.getString(context)),
              ),
              const PopupMenuDivider(),
              PopupMenuItem<String>(
                value: '-1',
                child: Text('all'.getString(context)),
              ),
              ..._groupList.map(
                (g) => PopupMenuItem<String>(
                  value: g.groupId.toString(),
                  child: Text(g.groupName),
                ),
              ),
            ],
          ),
          // 对应原项目溢出菜单：导出使用的书源、点击书名打开详情
          PopupMenuButton<String>(
            onSelected: _onAppBarMenuSelected,
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'export_source',
                child: Text('export_used_source'.getString(context)),
              ),
              AccentCheckedPopupMenuItem(
                value: 'open_book_info',
                checked: AppConfig.instance.openBookInfoByClickTitle,
                label: 'open_book_info_by_click_title'.getString(context),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            // 使用 DragSelectReorderableListView（方案 A）实现拖拽多选 + 拖拽排序协作
            // 对应原项目 RecyclerView + DragSelectTouchHelper + ItemTouchHelper 三组件协作
            // - slideSelect=true 对齐原项目 activeSlideSelect()：页面打开即处于 SLIDE 选择模式
            // - DragSelectConfig(slideAreaLeft: 16, slideAreaRight: 0.5) 对齐原项目 setSlideArea(16, 50)
            // - reorderEnabled 对齐原项目 itemTouchCallback.isCanDrag = (bookSort == 3)
            // - DragSelectMode.toggleAndReverse 对齐原项目 Mode.ToggleAndReverse
            child: DragSelectReorderableListView(
              itemCount: displayBooks.length,
              reorderEnabled: _canDrag,
              config: const DragSelectConfig(
                // 对齐原项目 setSlideArea(16, 50)：
                // slideAreaLeft=16 为绝对像素，slideAreaRight=0 走默认比例 0.5（前 50%）
                slideAreaLeft: 16,
              ),
              callback: _BookshelfDragSelectCallback(
                books: displayBooks,
                onSelectChange: (index, selected) {
                  if (index < 0 || index >= displayBooks.length) return;
                  _vm.toggleBookSelection(displayBooks[index]);
                },
              ),
              selectedIndices: _getSelectedIndices(displayBooks),
              onReorder: _canDrag
                  ? (oldIndex, newIndex) => _onReorderItem(oldIndex, newIndex)
                  : (_, _) {},
              keyBuilder: (index) => ValueKey(displayBooks[index].bookUrl),
              itemBuilder: (context, index) =>
                  _buildBookItem(displayBooks[index], index),
            ),
          ),
          SelectActionBar(
            selectCount: _selectedBooks.length,
            allCount: displayBooks.length,
            mainActionText: 'move_to_group'.getString(context),
            callback: SelectActionBarCallback(
              onSelectAll: (selectAll) =>
                  _vm.setSelectAll(selectAll, displayBooks),
              onRevertSelection: () => _vm.revertSelection(displayBooks),
              onClickSelectBarMainAction: () =>
                  _selectGroup(_groupRequestCode, 0),
            ),
            actions: [
              PopupMenuItem(
                value: 'update_toc',
                child: Text('update_toc'.getString(context)),
              ),
              PopupMenuItem(
                value: 'delete',
                child: Text('delete'.getString(context)),
              ),
              PopupMenuItem(
                value: 'enable_update',
                child: Text('allow_update'.getString(context)),
              ),
              PopupMenuItem(
                value: 'disable_update',
                child: Text('disable_update'.getString(context)),
              ),
              PopupMenuItem(
                value: 'add_to_group',
                child: Text('add_to_group_action'.getString(context)),
              ),
              PopupMenuItem(
                value: 'remove_to_group',
                child: Text('remove_group'.getString(context)),
              ),
              PopupMenuItem(
                value: 'change_source',
                child: Text('change_source_batch'.getString(context)),
              ),
              PopupMenuItem(
                value: 'clear_cache',
                child: Text('clear_cache'.getString(context)),
              ),
              PopupMenuItem(
                value: 'save_cover',
                child: Text('save_cover'.getString(context)),
              ),
              PopupMenuItem(
                value: 'restore_network_covers',
                child: Text('restore_network_covers'.getString(context)),
              ),
              PopupMenuItem(
                value: 'restore_source_covers',
                child: Text('restore_source_covers'.getString(context)),
              ),
              PopupMenuItem(
                value: 'check_interval',
                child: Text('select_interval'.getString(context)),
              ),
              PopupMenuItem(
                value: 'auto_task_refresh',
                child: Text('auto_task_refresh'.getString(context)),
              ),
            ],
            onActionSelected: _onSelectBarMenu,
          ),
        ],
      ),
    );
  }

  Widget _buildBookItem(Book book, int index) {
    final isSelected = _selectedBooks.contains(book);
    return BookAdapter(
      key: ValueKey(book.bookUrl),
      book: book,
      isSelected: isSelected,
      groupList: _groupList,
      onSelected: (_) => _vm.toggleBookSelection(book),
      onDelete: () => _confirmDeleteBook(book),
      onSelectGroup: () {
        _actionBook = book;
        unawaited(_selectGroup(_itemGroupRequestCode, book.group));
      },
      onOpenBook: () => _openBook(book),
    );
  }

  /// 获取已选中项的索引集合（将 `List<Book>` 转换为 `Set<int>`）
  /// 对应原项目 BookAdapter.dragSelectCallback.currentSelectedId 的反向查询
  Set<int> _getSelectedIndices(List<Book> books) {
    final indices = <int>{};
    for (var i = 0; i < books.length; i++) {
      if (_selectedBooks.contains(books[i])) {
        indices.add(i);
      }
    }
    return indices;
  }

  Future<void> _onReorderItem(int oldIndex, int newIndex) async {
    final books = List<Book>.from(_displayBooks);
    final item = books.removeAt(oldIndex);
    books.insert(newIndex, item);
    for (var i = 0; i < books.length; i++) {
      books[i] = books[i].copyWith(order: i);
    }
    await _vm.updateBooks(books);
  }

  Future<void> _switchGroup(String groupIdStr) async {
    final groupId = int.tryParse(groupIdStr) ?? -1;
    // 对应原项目 onCompatOptionsItemSelected 中 item.groupId == R.id.menu_group 的逻辑
    String groupName;
    if (groupId == -1) {
      groupName = AppI18n.t('all');
    } else {
      final group = _groupList.firstWhere(
        (g) => g.groupId == groupId,
        orElse: () =>
            BookGroup(groupId: groupId, groupName: AppI18n.t('no_group_label')),
      );
      groupName = group.groupName;
    }
    setState(() {
      _currentGroupId = groupId;
      _groupName = groupName;
    });
    _subscribeBooks();
  }

  void _onAppBarMenuSelected(String value) {
    switch (value) {
      case 'open_book_info':
        AppConfig.instance.openBookInfoByClickTitle =
            !AppConfig.instance.openBookInfoByClickTitle;
        setState(() {});
        break;
      case 'export_source':
        unawaited(_exportUsedBookSources());
        break;
    }
  }

  /// 仅更新已选书籍的目录（对应上游 update_toc_submitted）
  ///
  /// 与书架下拉刷新（整组更新）区分：这里只把选中书籍加入更新队列，
  /// 不触碰其它书，适合几十上百本的书架里挑几本更新。
  Future<void> _updateSelectedToc(List<Book> selection) async {
    final mainVm = ref.read(mainViewModelProvider.notifier);
    await mainVm.upToc(selection);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          I18nFmt.updateTocSubmitted(selection.length),
        ),
      ),
    );
  }

  /// 弹出 cron 输入后批量生成目录更新任务
  /// （对应上游 showCreateBookUpdateTasksDialog 的 Cron 校验交互）
  Future<void> _promptAndGenerateAutoTasks(List<Book> selection) async {
    final controller = TextEditingController(text: AutoTask.defaultCron);
    final cron = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('create_book_update_task'.getString(ctx)),
        content: TextField(
          controller: controller,
          decoration: InputDecoration(
            labelText: 'auto_task_cron'.getString(ctx),
            hintText: AutoTask.defaultCron,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('cancel'.getString(ctx)),
          ),
          TextButton(
            onPressed: () {
              final value = controller.text.trim();
              if (CronSchedule.parse(value) == null) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  SnackBar(
                    content: Text('auto_task_cron_invalid'.getString(ctx)),
                  ),
                );
                return;
              }
              Navigator.of(ctx).pop(value);
            },
            child: Text('ok'.getString(ctx)),
          ),
        ],
      ),
    );
    if (cron == null || !mounted) return;
    await _generateAutoTasks(selection, cron);
  }

  /// 批量生成目录更新任务（对应上游 buildBookUpdateTasks）
  Future<void> _generateAutoTasks(
    List<Book> selection, [
    String cron = AutoTask.defaultCron,
  ]) async {
    final existing = await appDb.autoTaskDao.all;
    final tasks = AutoTask.buildBookUpdateTasks(selection, existing, cron);
    await appDb.autoTaskDao.insertAll(tasks);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          I18nFmt.autoTaskGeneratedCountArg(tasks.length),
        ),
      ),
    );
  }

  Future<void> _exportUsedBookSources() async {
    final path = await _vm.saveAllUseBookSourceToFile();
    if (!mounted) return;
    if (path == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppI18n.t('export_book_source_failed'))),
      );
      return;
    }
    final location = await fs.getSaveLocation(
      suggestedName: 'bookSource.json',
      acceptedTypeGroups: const [
        fs.XTypeGroup(label: 'json', extensions: ['json']),
      ],
    );
    if (location == null) return;
    final destFile = File(location.path);
    await File(path).copy(destFile.path);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          I18nFmt.exportSuccessPathArg(destFile.path),
        ),
      ),
    );
  }

  void _onSelectBarMenu(String action) {
    final selection = List<Book>.from(_selectedBooks);
    if (selection.isEmpty) return;

    switch (action) {
      case 'update_toc':
        // 仅更新已选书籍的目录（对应上游 update_toc_submitted）
        unawaited(_updateSelectedToc(selection));
        break;
      case 'delete':
        unawaited(_confirmDeleteBooks(selection));
        break;
      case 'enable_update':
        unawaited(_vm.upCanUpdate(selection, true));
        break;
      case 'disable_update':
        unawaited(_vm.upCanUpdate(selection, false));
        break;
      case 'add_to_group':
        unawaited(_selectGroup(_addToGroupRequestCode, 0));
        break;
      // 批量移出分组（对应上游 menu_remove_to_group）
      case 'remove_to_group':
        unawaited(_selectGroup(_removeFromGroupRequestCode, 0));
        break;
      case 'change_source':
        _showChangeSourceDialog(selection);
        break;
      case 'clear_cache':
        unawaited(_vm.clearCache(selection));
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('cache_cleared'.getString(context))),
          );
        }
        break;
      case 'check_interval':
        _vm.checkSelectedInterval(_displayBooks);
        break;
      case 'auto_task_refresh':
        // 批量生成目录更新任务（对应上游菜单批量生成 + cron 输入校验）
        unawaited(_promptAndGenerateAutoTasks(selection));
        break;
      case 'save_cover':
        unawaited(_saveSelectedCovers(selection));
        break;
      case 'restore_network_covers':
        unawaited(_confirmRestoreCovers(
          selection,
          'restore_network_covers_confirm',
          sourceCovers: false,
        ));
        break;
      case 'restore_source_covers':
        unawaited(_confirmRestoreCovers(
          selection,
          'restore_source_covers_confirm',
          sourceCovers: true,
        ));
        break;
    }
  }

  /// 确认后批量恢复封面（对应上游 confirmRestoreNetworkCovers/SourceCovers）
  Future<void> _confirmRestoreCovers(
    List<Book> selection,
    String confirmKey, {
    required bool sourceCovers,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          sourceCovers
              ? 'restore_source_covers'.getString(ctx)
              : 'restore_network_covers'.getString(ctx),
        ),
        content: Text(confirmKey.getString(ctx)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('cancel'.getString(ctx)),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text('ok'.getString(ctx)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final count = sourceCovers
        ? await _vm.restoreSourceCovers(selection)
        : await _vm.restoreNetworkCovers(selection);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          sourceCovers
              ? I18nFmt.restoreSourceCoverResult(count)
              : I18nFmt.restoreNetworkCoverResult(count),
        ),
      ),
    );
  }

  /// 批量保存选中书籍的网络封面（对应 D12「批量保存网络封面」）
  Future<void> _saveSelectedCovers(List<Book> selection) async {
    // 下载期间给个等待提示，书多时耗时明显
    unawaited(showWaitDialog(context, message: AppI18n.t('save_cover')));
    final result = await _vm.saveBookCovers(selection);
    if (!mounted) return;
    hideWaitDialog(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          AppI18n.tFormat('save_cover_result', [result.count, result.dir]),
        ),
      ),
    );
  }

  Future<void> _selectGroup(int requestCode, int groupId) async {
    final result = await showDialog<int>(
      context: context,
      builder: (_) =>
          GroupSelectDialog(groupId: groupId, requestCode: requestCode),
    );
    if (result == null) return;
    await _upGroup(requestCode, result);
  }

  Future<void> _upGroup(int requestCode, int groupId) async {
    switch (requestCode) {
      case _groupRequestCode:
        final updated = _selectedBooks
            .map((book) => book.copyWith(group: groupId))
            .toList();
        await _vm.updateBooks(updated);
        break;
      case _itemGroupRequestCode:
        final book = _actionBook;
        if (book != null) {
          await _vm.updateBook(book.copyWith(group: groupId));
        }
        break;
      case _addToGroupRequestCode:
        final updated = _selectedBooks
            .map((book) => book.copyWith(group: book.group | groupId))
            .toList();
        await _vm.updateBooks(updated);
        break;
      case _removeFromGroupRequestCode:
        // 位掩码移除分组，保留其它分组（上游 selectGroup 的 remove 语义）
        final updated = _selectedBooks
            .map((book) => book.copyWith(group: book.group & ~groupId))
            .toList();
        await _vm.updateBooks(updated);
        break;
    }
  }

  void _showChangeSourceDialog(List<Book> books) {
    unawaited(
      showDialog(
        context: context,
        builder: (_) => SourcePickerDialog(
          onSourceSelected: (BookSource source) {
            unawaited(_vm.changeSource(books, source));
          },
        ),
      ),
    );
  }

  Future<void> _confirmDeleteBooks(List<Book> books) =>
      _confirmDeleteBooksImpl(state: this, books: books);

  Future<void> _confirmDeleteBook(Book book) =>
      _confirmDeleteBookImpl(state: this, book: book);

  void _openBook(Book book) {
    if (AppConfig.instance.openBookInfoByClickTitle) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) =>
              BookInfoActivity(name: book.name, author: book.author),
        ),
      );
    } else {
      _vm.toggleBookSelection(book);
    }
  }
}

/// 书架拖拽选择回调（对齐原项目 BookAdapter.dragSelectCallback）
///
/// 使用 DragSelectMode.toggleAndReverse 模式（DragSelectConfig 默认值），
/// 对应原项目 `Mode.ToggleAndReverse`。选中状态由 BookshelfManageViewModel 维护。
class _BookshelfDragSelectCallback extends DragSelectCallback {
  final List<Book> books;
  final void Function(int index, bool selected) _onSelectChange;

  _BookshelfDragSelectCallback({
    required this.books,
    required this._onSelectChange,
  });

  @override
  bool isIndexSelectable(int index) => index >= 0 && index < books.length;

  @override
  void onSelectChange(int index, bool selected) =>
      _onSelectChange(index, selected);
}
