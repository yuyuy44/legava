/// 书架管理界面 - 对应原 Android 项目的 BookshelfManageActivity.kt
library;

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:file_selector/file_selector.dart' as fs;
import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava_flutter/constants/app_log.dart';
import 'package:legava_flutter/data/app_database.dart';
import 'package:legava_flutter/data/entities/book.dart';
import 'package:legava_flutter/data/entities/book_group.dart';
import 'package:legava_flutter/data/entities/book_source.dart';
import 'package:legava_flutter/helpers/book/book_extensions.dart';
import 'package:legava_flutter/helpers/config/app_config.dart';
import 'package:legava_flutter/helpers/config/local_config.dart';
import 'package:legava_flutter/ui/book/group/group_manage_dialog.dart';
import 'package:legava_flutter/ui/book/group/group_select_dialog.dart';
import 'package:legava_flutter/ui/main/bookshelf/bookshelf_view_model.dart';
import 'package:legava_flutter/ui/book/info/book_info_activity.dart';
import 'package:legava_flutter/ui/book/manage/book_adapter.dart';
import 'package:legava_flutter/ui/book/manage/bookshelf_manage_view_model.dart';
import 'package:legava_flutter/ui/book/manage/source_picker_dialog.dart';
import 'package:legava_flutter/ui/widget/dialog/wait_dialog.dart';
import 'package:legava_flutter/ui/widget/popup_action.dart'; // AccentCheckedPopupMenuItem
import 'package:legava_flutter/ui/widget/recycler/drag_select_touch_helper.dart'; // DragSelectReorderableListView
import 'package:legava_flutter/ui/widget/select_action_bar.dart';
import 'package:legava_flutter/utils/app_i18n.dart';
import 'package:legava_flutter/utils/string_extensions.dart';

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
      _initGroupName();
      _subscribeGroups();
      _subscribeBooks();
    });
  }

  @override
  void dispose() {
    _booksSubscription?.cancel();
    _groupsSubscription?.cancel();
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
    _booksSubscription?.cancel();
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
    _displayCacheValue =
        key.isEmpty ? _allBooks : _allBooks.where((b) => b.contains(key)).toList();
    return _displayCacheValue!;
  }

  BookshelfManageViewModel get _vm =>
      ref.read(bookshelfManageProvider.notifier);

  List<Book> get _selectedBooks =>
      ref.watch(bookshelfManageProvider).selectedBooks;

  void _onSearchChanged() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final displayBooks = _displayBooks;

    ref.listen<BookshelfManageState>(bookshelfManageProvider, (prev, next) {
      if (next.isBatchChangingSource &&
          (prev == null || !prev.isBatchChangingSource)) {
        if (!mounted) return;
        showWaitDialog(
          context,
          message: next.batchChangeSourceProcess.isEmpty
              ? AppI18n.t('batch_change_source_in_progress')
              : next.batchChangeSourceProcess,
          onCancel: () => _vm.cancelBatchChangeSource(),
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
          showWaitDialog(
            context,
            message: next.batchChangeSourceProcess,
            onCancel: () => _vm.cancelBatchChangeSource(),
          );
        }
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: Text(AppI18n.tFormat('screen_arg', [_groupName])),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'search_book'.getString(context),
                prefixIcon: const Icon(Icons.search),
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
                GroupManageDialog.show(context);
              } else {
                _switchGroup(value);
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
              slideSelect: true,
              reorderEnabled: _canDrag,
              config: const DragSelectConfig(
                // 对齐原项目 setSlideArea(16, 50)：
                // slideAreaLeft=16 为绝对像素，slideAreaRight=0 走默认比例 0.5（前 50%）
                slideAreaLeft: 16,
                slideAreaRight: 0,
              ),
              callback: _BookshelfDragSelectCallback(
                books: displayBooks,
                onSelectChange: (index, selected) {
                  if (index < 0 || index >= displayBooks.length) return;
                  _vm.toggleBookSelection(displayBooks[index]);
                },
              ),
              selectedIndices: _getSelectedIndices(displayBooks),
              onReorder: _canDrag ? (oldIndex, newIndex) => _onReorderItem(oldIndex, newIndex) : (_, _) {},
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
              PopupMenuItem(value: 'delete', child: Text('delete'.getString(context))),
              PopupMenuItem(value: 'enable_update', child: Text('allow_update'.getString(context))),
              PopupMenuItem(value: 'disable_update', child: Text('disable_update'.getString(context))),
              PopupMenuItem(value: 'add_to_group', child: Text('add_to_group_action'.getString(context))),
              PopupMenuItem(value: 'change_source', child: Text('change_source_batch'.getString(context))),
              PopupMenuItem(value: 'clear_cache', child: Text('clear_cache'.getString(context))),
              PopupMenuItem(value: 'check_interval', child: Text('select_interval'.getString(context))),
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
        _selectGroup(_itemGroupRequestCode, book.group);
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
        orElse: () => BookGroup(groupId: groupId, groupName: AppI18n.t('no_group_label'), order: 0),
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
        _exportUsedBookSources();
        break;
    }
  }

  Future<void> _exportUsedBookSources() async {
    final path = await _vm.saveAllUseBookSourceToFile();
    if (!mounted) return;
    if (path == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(AppI18n.t('export_book_source_failed'))));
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
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(AppI18n.tFormat('export_success_path_arg', [destFile.path]))));
  }

  void _onSelectBarMenu(String action) {
    final selection = List<Book>.from(_selectedBooks);
    if (selection.isEmpty) return;

    switch (action) {
      case 'delete':
        _confirmDeleteBooks(selection);
        break;
      case 'enable_update':
        _vm.upCanUpdate(selection, true);
        break;
      case 'disable_update':
        _vm.upCanUpdate(selection, false);
        break;
      case 'add_to_group':
        _selectGroup(_addToGroupRequestCode, 0);
        break;
      case 'change_source':
        _showChangeSourceDialog(selection);
        break;
      case 'clear_cache':
        _vm.clearCache(selection);
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('cache_cleared'.getString(context))));
        }
        break;
      case 'check_interval':
        _vm.checkSelectedInterval(_displayBooks);
        break;
    }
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
    }
  }

  void _showChangeSourceDialog(List<Book> books) {
    showDialog(
      context: context,
      builder: (_) => SourcePickerDialog(
        onSourceSelected: (BookSource source) {
          _vm.changeSource(books, source);
        },
      ),
    );
  }

  Future<void> _confirmDeleteBooks(List<Book> books) async {
    // 对应原项目 BookshelfManageActivity.alertDelSelection
    // 检查是否有本地书籍
    final hasLocalBook = books.any((book) => book.isLocal);
    bool deleteOriginal = LocalConfig.deleteBookOriginal;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text('delete'.getString(dialogContext)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(AppI18n.tFormat('confirm_delete_count_arg', [books.length])),
              // 对于本地书籍显示"删除原文件"选项（对应原项目 Line 325-341）
              if (hasLocalBook)
                CheckboxListTile(
                  value: deleteOriginal,
                  title: Text('delete_original_file'.getString(dialogContext)),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  onChanged: (value) {
                    setDialogState(() {
                      deleteOriginal = value ?? false;
                    });
                  },
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text('cancel'.getString(dialogContext)),
            ),
            TextButton(
              onPressed: () {
                // 保存删除原文件选项（对应原项目 Line 338）
                if (hasLocalBook) {
                  LocalConfig.deleteBookOriginal = deleteOriginal;
                }
                Navigator.pop(dialogContext, true);
              },
              child: Text('confirm'.getString(dialogContext)),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true) return;
    await _vm.deleteBooks(books, deleteOriginal: hasLocalBook ? LocalConfig.deleteBookOriginal : false);
    _vm.setSelectAll(false, _displayBooks);
    // 删除后刷新书架
    if (mounted) {
      ref.read(bookshelfProvider.notifier).loadBooks();
    }
  }

  Future<void> _confirmDeleteBook(Book book) async {
    // 对应原项目 BookshelfManageActivity.deleteBook Line 375-404
    bool deleteOriginal = LocalConfig.deleteBookOriginal;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text('delete'.getString(dialogContext)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(AppI18n.tFormat('confirm_delete_book_arg', [book.name])),
              // 对于本地书籍显示"删除原文件"选项（对应原项目 Line 382-396）
              if (book.isLocal)
                CheckboxListTile(
                  value: deleteOriginal,
                  title: Text('delete_original_file'.getString(dialogContext)),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  onChanged: (value) {
                    setDialogState(() {
                      deleteOriginal = value ?? false;
                    });
                  },
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text('cancel'.getString(dialogContext)),
            ),
            TextButton(
              onPressed: () {
                // 保存删除原文件选项（对应原项目 Line 399-401）
                if (book.isLocal) {
                  LocalConfig.deleteBookOriginal = deleteOriginal;
                }
                Navigator.pop(dialogContext, true);
              },
              child: Text('confirm'.getString(dialogContext)),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true) return;
    await _vm.deleteBook(book, deleteOriginal: book.isLocal ? LocalConfig.deleteBookOriginal : false);
    // 删除后刷新书架
    if (mounted) {
      ref.read(bookshelfProvider.notifier).loadBooks();
    }
  }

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
