/// RSS 源管理主页面 - 对应原项目的 RssSourceActivity.kt
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:file_selector/file_selector.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/rss_source.dart';
import 'package:legado_flutter/ui/association/import_rss_source_dialog.dart';
import 'package:legado_flutter/ui/qrcode/qrcode_result.dart';
import 'package:legado_flutter/ui/rss/source/edit/rss_source_edit_activity.dart';
import 'package:legado_flutter/ui/rss/source/manage/group_manage_dialog.dart';
import 'package:legado_flutter/ui/rss/source/manage/rss_source_adapter.dart';
import 'package:legado_flutter/ui/rss/source/manage/rss_source_sort.dart';
import 'package:legado_flutter/ui/rss/source/manage/rss_source_view_model.dart';
import 'package:legado_flutter/ui/widget/dialog/text_dialog.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// RSS 源管理主页面
class RssSourceActivity extends ConsumerStatefulWidget {
  const RssSourceActivity({super.key});

  @override
  ConsumerState<RssSourceActivity> createState() => _RssSourceActivityState();
}

class _RssSourceActivityState extends ConsumerState<RssSourceActivity>
    implements RssSourceCallback {
  final _searchController = TextEditingController();
  List<RssSource> _sources = [];
  Set<String> _selectedSourceUrls = {}; // 选中的源URL集合（使用sourceUrl作为唯一标识）
  bool _isSelectionMode = false; // 是否在选择模式
  StreamSubscription<List<RssSource>>? _sourcesSubscription;
  String _currentSearchKey = '';
  bool _isSearching = false; // 搜索框是否展开
  // 排序状态（对应原项目 sort / sortAscending）
  RssSourceSort _sortType = RssSourceSort.defaultSort;
  bool _sortAscending = true;
  // 分组列表（对应原项目 groups / groupMenu）
  List<String> _groups = [];
  StreamSubscription<List<String>>? _groupsSubscription;

  @override
  void initState() {
    super.initState();
    _listenSourcesStream();
    _listenGroupsStream();
  }

  @override
  void dispose() {
    _sourcesSubscription?.cancel();
    _groupsSubscription?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  /// 监听源列表数据变化，使用 Stream 替代 .first
  void _listenSourcesStream({String? searchKey}) {
    _sourcesSubscription?.cancel();
    _currentSearchKey = searchKey ?? _currentSearchKey;

    Stream<List<RssSource>> stream;
    if (_currentSearchKey.isEmpty) {
      stream = appDb.rssSourceDao.flowAll();
    } else if (_currentSearchKey == 'enabled') {
      stream = appDb.rssSourceDao.flowEnabled();
    } else if (_currentSearchKey == 'disabled') {
      stream = appDb.rssSourceDao.flowDisabled();
    } else if (_currentSearchKey == 'need_login') {
      stream = appDb.rssSourceDao.flowLogin();
    } else if (_currentSearchKey == 'no_group') {
      stream = appDb.rssSourceDao.flowNoGroup();
    } else if (_currentSearchKey.startsWith('group:')) {
      final group = _currentSearchKey.substring(6);
      stream = appDb.rssSourceDao.flowGroupSearch(group);
    } else {
      stream = appDb.rssSourceDao.flowSearch(_currentSearchKey);
    }

    _sourcesSubscription = stream.listen((sources) {
      if (mounted) {
        setState(() {
          _sources = _sortSources(sources, _sortType, _sortAscending);
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isSearching && _currentSearchKey.isEmpty,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        // 搜索状态下按返回清空搜索（对应原项目搜索状态下按返回键行为）
        if (_currentSearchKey.isNotEmpty) {
          _searchController.clear();
          _currentSearchKey = '';
          _isSearching = false;
          _listenSourcesStream();
        }
      },
      child: Scaffold(
      appBar: AppBar(
        title: const Text('RSS 源管理'),
        actions: [
          // 排序按钮（对应原项目 ic_sort showAsAction="always"）
          PopupMenuButton<String>(
            icon: const Icon(Icons.sort),
            tooltip: '排序',
            onSelected: _handleSortAction,
            itemBuilder: (context) => [
              // 降序开关（对应原项目 menu_sort_desc checkable）
              CheckedPopupMenuItem<String>(
                value: 'sort_desc',
                checked: !_sortAscending,
                child: const Text('降序'),
              ),
              const PopupMenuDivider(),
              // 排序方式（对应原项目 menu_group_sort checkableBehavior="single"）
              ...RssSourceSort.values.map((sortType) {
                String label;
                switch (sortType) {
                  case RssSourceSort.defaultSort:
                    label = '手动排序';
                  case RssSourceSort.name:
                    label = '名称排序';
                  case RssSourceSort.url:
                    label = 'URL排序';
                  case RssSourceSort.enable:
                    label = '启用状态排序';
                }
                return CheckedPopupMenuItem<String>(
                  value: 'sort_${sortType.name}',
                  checked: _sortType == sortType,
                  child: Text(label),
                );
              }),
            ],
          ),
          // 分组按钮（对应原项目 ic_groups showAsAction="always"）
          PopupMenuButton<String>(
            icon: const Icon(Icons.group),
            tooltip: '分组',
            onSelected: _handleGroupAction,
            itemBuilder: (context) => [
              // 分组管理（对应原项目 menu_group_manage）
              const PopupMenuItem(
                value: 'group_manage',
                child: Text('分组管理'),
              ),
              const PopupMenuDivider(),
              // 固定分组过滤（对应原项目菜单中的分组子菜单）
              const PopupMenuItem(
                value: 'filter_enabled',
                child: Text('已启用'),
              ),
              const PopupMenuItem(
                value: 'filter_disabled',
                child: Text('已禁用'),
              ),
              const PopupMenuItem(
                value: 'filter_need_login',
                child: Text('需要登录'),
              ),
              const PopupMenuItem(
                value: 'filter_no_group',
                child: Text('无分组'),
              ),
              // 动态分组列表（对应原项目 source_group）
              if (_groups.isNotEmpty) const PopupMenuDivider(),
              ..._groups.map(
                (group) => PopupMenuItem(
                  value: 'filter_group:$group',
                  child: Text(group),
                ),
              ),
            ],
          ),
          // 更多操作菜单（对应原项目 rss_source.xml showAsAction="never"）
          PopupMenuButton<String>(
            onSelected: _onMenuSelected,
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'add', child: Text('添加')),
              const PopupMenuItem(value: 'import_local', child: Text('本地导入')),
              const PopupMenuItem(value: 'import_online', child: Text('在线导入')),
              const PopupMenuItem(value: 'import_qr', child: Text('二维码导入')),
              const PopupMenuItem(value: 'import_default', child: Text('导入默认')),
              const PopupMenuItem(value: 'export', child: Text('导出')),
              const PopupMenuItem(value: 'help', child: Text('帮助')),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // 搜索框（对应原项目 Line 195-212）
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: '搜索RSS源',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          _isSearching = false;
                          _listenSourcesStream();
                        },
                      )
                    : null,
              ),
              onChanged: (value) {
                _isSearching = value.isNotEmpty;
                _listenSourcesStream(searchKey: value.isEmpty ? null : value);
              },
            ),
          ),
          // 源列表（对应原项目 Line 180-193）
          Expanded(
            child: _sources.isEmpty
                ? const Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.rss_feed, size: 64, color: Colors.grey),
                        SizedBox(height: 16),
                        Text(
                          '暂无RSS源',
                          style: TextStyle(fontSize: 18, color: Colors.grey),
                        ),
                      ],
                    ),
                  )
                : _isSelectionMode
                    ? _buildSelectionListView()
                    : _buildReorderableListView(),
          ),
          // 选择操作栏（对应原项目 Line 214-219）
          if (_isSelectionMode) _buildSelectActionBar(),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          // 跳转到编辑页面添加新源（对应原项目 Line 120）
          _navigateToEdit(null);
        },
        child: const Icon(Icons.add),
      ),
    ),
    );
  }

  /// 构建可拖拽排序的列表（对应原项目 ItemTouchHelper 拖拽排序）
  /// 仅在非选择模式下使用 ReorderableListView
  Widget _buildReorderableListView() {
    return ReorderableListView.builder(
      buildDefaultDragHandles: false,
      itemCount: _sources.length,
      onReorderItem: _onReorderItem,
      itemBuilder: (context, index) {
        final source = _sources[index];

        return Dismissible(
          key: Key(source.sourceUrl),
          direction: DismissDirection.endToStart,
          background: Container(
            color: Colors.red,
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 16),
            child: const Icon(Icons.delete, color: Colors.white),
          ),
          confirmDismiss: (direction) async {
            return await _confirmDelete(source);
          },
          onDismissed: (direction) {
            _deleteSource(source);
          },
          child: ListTile(
            key: ValueKey(source.sourceUrl),
            title: Text(source.sourceName),
            subtitle: Text(source.sourceUrl),
            leading: ReorderableDragStartListener(
              index: index,
              child: const Icon(Icons.drag_handle),
            ),
            trailing: Switch(
              value: source.enabled,
              onChanged: (value) {
                _toggleEnabled(source, value);
              },
            ),
            onTap: () {
              _navigateToEdit(source.sourceUrl);
            },
            onLongPress: () {
              _toggleSelectionMode();
              _toggleSelection(source.sourceUrl);
            },
          ),
        );
      },
    );
  }

  /// 构建选择模式的列表（对应原项目选择模式下的列表）
  Widget _buildSelectionListView() {
    return ListView.builder(
      itemCount: _sources.length,
      itemBuilder: (context, index) {
        final source = _sources[index];
        final isSelected = _selectedSourceUrls.contains(source.sourceUrl);

        return Dismissible(
          key: Key(source.sourceUrl),
          direction: DismissDirection.endToStart,
          background: Container(
            color: Colors.red,
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 16),
            child: const Icon(Icons.delete, color: Colors.white),
          ),
          confirmDismiss: (direction) async {
            return await _confirmDelete(source);
          },
          onDismissed: (direction) {
            _deleteSource(source);
          },
          child: ListTile(
            key: ValueKey(source.sourceUrl),
            selected: isSelected,
            title: Text(source.sourceName),
            subtitle: Text(source.sourceUrl),
            leading: Checkbox(
              value: isSelected,
              onChanged: (value) {
                _toggleSelection(source.sourceUrl);
              },
            ),
            trailing: Switch(
              value: source.enabled,
              onChanged: (value) {
                _toggleEnabled(source, value);
              },
            ),
            onTap: () {
              _toggleSelection(source.sourceUrl);
            },
            onLongPress: () {
              _toggleSelectionMode();
              _toggleSelection(source.sourceUrl);
            },
          ),
        );
      },
    );
  }

  /// 构建选择操作栏
  Widget _buildSelectActionBar() {
    return Container(
      color: Theme.of(context).primaryColor,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Text(
            '已选中 ${_selectedSourceUrls.length} 项',
            style: const TextStyle(color: Colors.white),
          ),
          const Spacer(),
          IconButton(
            icon: const Icon(Icons.check, color: Colors.white),
            tooltip: '全选',
            onPressed: _selectAll,
          ),
          IconButton(
            icon: const Icon(Icons.swap_horiz, color: Colors.white),
            tooltip: '反选',
            onPressed: _revertSelection,
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, color: Colors.white),
            onSelected: _onSelectionMenuSelected,
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'enable', child: Text('启用选中')),
              const PopupMenuItem(value: 'disable', child: Text('禁用选中')),
              const PopupMenuItem(value: 'add_group', child: Text('添加到分组')),
              const PopupMenuItem(value: 'remove_group', child: Text('从分组移除')),
              const PopupMenuItem(value: 'top', child: Text('置顶')),
              const PopupMenuItem(value: 'bottom', child: Text('置底')),
              const PopupMenuItem(value: 'export', child: Text('导出选中')),
              const PopupMenuItem(value: 'share', child: Text('分享选中')),
              const PopupMenuItem(value: 'check_interval', child: Text('区间选择')),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.delete, color: Colors.white),
            tooltip: '删除',
            onPressed: _deleteSelected,
          ),
        ],
      ),
    );
  }

  /// 监听分组列表数据变化（对应原项目 initGroupFlow）
  void _listenGroupsStream() {
    _groupsSubscription?.cancel();
    _groupsSubscription = appDb.rssSourceDao.flowGroups().listen((groups) {
      if (mounted) {
        setState(() {
          _groups = groups;
        });
      }
    });
  }

  /// 处理排序菜单操作（对应原项目 action_sort 子菜单）
  void _handleSortAction(String action) {
    if (action == 'sort_desc') {
      // 切换降序（对应原项目 menu_sort_desc）
      setState(() {
        _sortAscending = !_sortAscending;
      });
      _applySort();
    } else if (action.startsWith('sort_')) {
      final sortName = action.substring(5);
      final sortType = RssSourceSort.values.firstWhere(
        (e) => e.name == sortName,
        orElse: () => RssSourceSort.defaultSort,
      );
      setState(() {
        _sortType = sortType;
      });
      _applySort();
    }
  }

  /// 应用排序到当前源列表
  void _applySort() {
    setState(() {
      _sources = _sortSources(_sources, _sortType, _sortAscending);
    });
  }

  /// 对源列表进行排序（对应原项目 BookSourceActivity sort 逻辑）
  List<RssSource> _sortSources(
    List<RssSource> data,
    RssSourceSort sort,
    bool ascending,
  ) {
    final sorted = List<RssSource>.from(data);
    if (sort == RssSourceSort.defaultSort) {
      sorted.sort((a, b) => a.customOrder.compareTo(b.customOrder));
      if (!ascending) {
        return sorted.reversed.toList();
      }
      return sorted;
    }
    if (ascending) {
      switch (sort) {
        case RssSourceSort.name:
          sorted.sort((a, b) => a.sourceName.compareTo(b.sourceName));
        case RssSourceSort.url:
          sorted.sort((a, b) => a.sourceUrl.compareTo(b.sourceUrl));
        case RssSourceSort.enable:
          sorted.sort((a, b) {
            var sortNum = -(a.enabled ? 1 : 0).compareTo(b.enabled ? 1 : 0);
            if (sortNum == 0) {
              sortNum = a.sourceName.compareTo(b.sourceName);
            }
            return sortNum;
          });
        case RssSourceSort.defaultSort:
          break;
      }
    } else {
      switch (sort) {
        case RssSourceSort.name:
          sorted.sort((a, b) => b.sourceName.compareTo(a.sourceName));
        case RssSourceSort.url:
          sorted.sort((a, b) => b.sourceUrl.compareTo(a.sourceUrl));
        case RssSourceSort.enable:
          sorted.sort((a, b) {
            var sortNum = (a.enabled ? 1 : 0).compareTo(b.enabled ? 1 : 0);
            if (sortNum == 0) {
              sortNum = a.sourceName.compareTo(b.sourceName);
            }
            return sortNum;
          });
        case RssSourceSort.defaultSort:
          break;
      }
    }
    return sorted;
  }

  /// 处理分组菜单操作（对应原项目 menu_group 子菜单）
  void _handleGroupAction(String action) {
    switch (action) {
      case 'group_manage':
        // 分组管理（对应原项目 menu_group_manage）
        showDialog(
          context: context,
          builder: (context) => const GroupManageDialog(),
        );
      case 'filter_enabled':
        // 已启用（对应原项目 menu_enabled_group）
        _searchController.text = 'enabled';
        _listenSourcesStream(searchKey: 'enabled');
      case 'filter_disabled':
        // 已禁用（对应原项目 menu_disabled_group）
        _searchController.text = 'disabled';
        _listenSourcesStream(searchKey: 'disabled');
      case 'filter_need_login':
        // 需要登录（对应原项目 menu_group_login）
        _searchController.text = 'need_login';
        _listenSourcesStream(searchKey: 'need_login');
      case 'filter_no_group':
        // 无分组（对应原项目 menu_group_null）
        _searchController.text = 'no_group';
        _listenSourcesStream(searchKey: 'no_group');
      default:
        // 动态分组（对应原项目 source_group）
        if (action.startsWith('filter_group:')) {
          final group = action.substring(13);
          _searchController.text = 'group:$group';
          _listenSourcesStream(searchKey: 'group:$group');
        }
    }
  }

  /// 菜单选择处理（对应原项目 Line 118-152）
  Future<void> _onMenuSelected(String value) async {
    switch (value) {
      case 'add':
        // 添加（对应原项目 menu_add）
        _navigateToEdit(null);
        break;

      case 'import_local':
        // 本地导入（对应原项目 Line 121-124）
        await _importLocalFile();
        break;

      case 'import_online':
        // 在线导入（对应原项目 Line 126, 350-380）
        _showImportOnlineDialog();
        break;

      case 'import_qr':
        // 二维码导入（对应原项目 Line 127）
        final result = await QrCodeResult.launch(context);
        if (!mounted) return;
        if (result != null && result.isNotEmpty) {
          showDialog(
            context: context,
            builder: (context) => ImportRssSourceDialog(source: result),
          );
        }
        break;

      case 'import_default':
        // 导入默认（对应原项目 Line 129）
        await _importDefaultSources();
        break;

      case 'export':
        // 导出（对应原项目 Line 162-169）
        await _exportSources(_sources);
        break;

      case 'help':
        // 显示帮助（对应原项目 Line 146）
        try {
          final mdText = await DefaultAssetBundle.of(
            context,
          ).loadString('assets/web/help/md/SourceMRssHelp.md');
          if (!mounted) return;
          showDialog(
            context: context,
            builder: (context) => TextDialog(
              title: '帮助',
              content: mdText,
              mode: TextDialogMode.md,
            ),
          );
        } catch (e) {
          if (!mounted) return;
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('加载帮助文件失败: $e')));
        }
        break;
    }
  }

  /// 显示在线导入对话框（对应原项目 Line 350-380）
  void _showImportOnlineDialog() {
    final controller = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('在线导入'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            hintText: '输入URL',
            prefixIcon: Icon(Icons.link),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () {
              final url = controller.text.trim();
              if (url.isNotEmpty) {
                Navigator.of(context).pop();
                showDialog(
                  context: context,
                  builder: (context) => ImportRssSourceDialog(source: url),
                );
              }
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  /// 选择菜单处理（对应原项目 Line 154-178）
  Future<void> _onSelectionMenuSelected(String value) async {
    final selectedSources = _getSelectedSources();
    if (selectedSources.isEmpty) return;

    switch (value) {
      case 'enable':
        // 启用选中（对应原项目 Line 156）
        await ref
            .read(rssSourceViewModelProvider.notifier)
            .enableSelection(selectedSources);
        _listenSourcesStream();
        break;

      case 'disable':
        // 禁用选中（对应原项目 Line 157）
        await ref
            .read(rssSourceViewModelProvider.notifier)
            .disableSelection(selectedSources);
        _listenSourcesStream();
        break;

      case 'add_group':
        // 添加到分组（对应原项目 Line 158）
        final selectedSources = _getSelectedSources();
        if (selectedSources.isEmpty) return;

        // 显示添加分组对话框
        final controller = TextEditingController();
        final navigator = Navigator.of(context);
        final messenger = ScaffoldMessenger.of(context);

        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('添加到分组'),
            content: TextField(
              controller: controller,
              decoration: const InputDecoration(hintText: '输入分组名称'),
            ),
            actions: [
              TextButton(
                onPressed: () => navigator.pop(),
                child: const Text('取消'),
              ),
              ElevatedButton(
                onPressed: () async {
                  final group = controller.text.trim();
                  if (group.isNotEmpty) {
                    navigator.pop();
                    await ref
                        .read(rssSourceViewModelProvider.notifier)
                        .selectionAddToGroups(selectedSources, group);
                    if (!mounted) return;
                    _listenSourcesStream();
                    messenger.showSnackBar(
                      const SnackBar(content: Text('已添加到分组')),
                    );
                  }
                },
                child: const Text('确定'),
              ),
            ],
          ),
        );
        break;

      case 'remove_group':
        // 从分组移除（对应原项目 Line 159）
        final selectedSources = _getSelectedSources();
        if (selectedSources.isEmpty) return;

        // 显示移除分组对话框
        final controller = TextEditingController();
        final navigator = Navigator.of(context);
        final messenger = ScaffoldMessenger.of(context);

        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('从分组移除'),
            content: TextField(
              controller: controller,
              decoration: const InputDecoration(hintText: '输入分组名称'),
            ),
            actions: [
              TextButton(
                onPressed: () => navigator.pop(),
                child: const Text('取消'),
              ),
              ElevatedButton(
                onPressed: () async {
                  final group = controller.text.trim();
                  if (group.isNotEmpty) {
                    navigator.pop();
                    await ref
                        .read(rssSourceViewModelProvider.notifier)
                        .selectionRemoveFromGroups(selectedSources, group);
                    if (!mounted) return;
                    _listenSourcesStream();
                    messenger.showSnackBar(
                      const SnackBar(content: Text('已从分组移除')),
                    );
                  }
                },
                child: const Text('确定'),
              ),
            ],
          ),
        );
        break;

      case 'top':
        // 置顶（对应原项目 Line 160）
        await ref
            .read(rssSourceViewModelProvider.notifier)
            .topSource(selectedSources);
        _listenSourcesStream();
        break;

      case 'bottom':
        // 置底（对应原项目 Line 161）
        await ref
            .read(rssSourceViewModelProvider.notifier)
            .bottomSource(selectedSources);
        _listenSourcesStream();
        break;

      case 'export':
        // 导出选中（对应原项目 Line 162-169）
        await _exportSources(selectedSources);
        break;

      case 'share':
        // 分享选中（对应原项目 Line 171-173）
        await _shareSources(selectedSources);
        break;

      case 'check_interval':
        // 区间选择（对应原项目 menu_check_selected_interval / adapter.checkSelectedInterval）
        _checkSelectedInterval();
        break;
    }
  }

  /// 获取选中的源列表
  List<RssSource> _getSelectedSources() {
    return _sources
        .where((source) => _selectedSourceUrls.contains(source.sourceUrl))
        .toList();
  }

  /// 区间选择（对应原项目 DragSelectTouchHelper.checkSelectedInterval）
  /// 选中第一个选中项和最后一个选中项之间的所有项
  void _checkSelectedInterval() {
    if (_selectedSourceUrls.isEmpty) return;

    // 找到选中项在当前列表中的最小和最大索引
    final selectedIndices = <int>[];
    for (var i = 0; i < _sources.length; i++) {
      if (_selectedSourceUrls.contains(_sources[i].sourceUrl)) {
        selectedIndices.add(i);
      }
    }
    if (selectedIndices.isEmpty) return;

    final minIndex = selectedIndices.reduce((a, b) => a < b ? a : b);
    final maxIndex = selectedIndices.reduce((a, b) => a > b ? a : b);

    setState(() {
      for (var i = minIndex; i <= maxIndex; i++) {
        _selectedSourceUrls.add(_sources[i].sourceUrl);
      }
    });
  }

  /// 拖拽排序处理（对应原项目 ItemTouchCallback）
  /// 使用 onReorderItem 回调，newIndex 已自动调整
  Future<void> _onReorderItem(int oldIndex, int newIndex) async {
    final source = _sources.removeAt(oldIndex);
    _sources.insert(newIndex, source);

    // 更新 customOrder 并保存
    for (var i = 0; i < _sources.length; i++) {
      _sources[i].customOrder = i;
    }
    await ref.read(rssSourceViewModelProvider.notifier).update(_sources);
    setState(() {});
  }

  /// 切换选择模式
  void _toggleSelectionMode() {
    setState(() {
      _isSelectionMode = !_isSelectionMode;
      if (!_isSelectionMode) {
        _selectedSourceUrls.clear();
      }
    });
  }

  /// 切换选中状态
  void _toggleSelection(String sourceUrl) {
    setState(() {
      if (_selectedSourceUrls.contains(sourceUrl)) {
        _selectedSourceUrls.remove(sourceUrl);
      } else {
        _selectedSourceUrls.add(sourceUrl);
      }

      // 如果没有选中项，退出选择模式
      if (_selectedSourceUrls.isEmpty) {
        _isSelectionMode = false;
      }
    });
  }

  /// 全选
  void _selectAll() {
    setState(() {
      _selectedSourceUrls.clear();
      for (var i = 0; i < _sources.length; i++) {
        _selectedSourceUrls.add(_sources[i].sourceUrl);
      }
    });
  }

  /// 反选
  void _revertSelection() {
    setState(() {
      final newSelection = <String>{};
      for (var i = 0; i < _sources.length; i++) {
        if (!_selectedSourceUrls.contains(_sources[i].sourceUrl)) {
          newSelection.add(_sources[i].sourceUrl);
        }
      }
      _selectedSourceUrls = newSelection;
    });
  }

  /// 删除选中
  Future<void> _deleteSelected() async {
    final selectedSources = _getSelectedSources();
    if (selectedSources.isEmpty) return;

    final confirmed = await _showDeleteConfirmDialog(selectedSources.length);
    if (!confirmed || !mounted) return;

    await ref.read(rssSourceViewModelProvider.notifier).del(selectedSources);
    setState(() {
      _selectedSourceUrls.clear();
      _isSelectionMode = false;
    });
    _listenSourcesStream();
  }

  /// 显示删除确认对话框
  Future<bool> _showDeleteConfirmDialog(int count) async {
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('删除'),
            content: Text('确定要删除选中的 $count 个源吗？'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('取消'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('确定'),
              ),
            ],
          ),
        ) ??
        false;
  }

  /// 确认删除（对应原项目 Line 382-390）
  Future<bool> _confirmDelete(RssSource source) async {
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('删除'),
            content: Text('确定要删除 "${source.sourceName}" 吗？'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('取消'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('确定'),
              ),
            ],
          ),
        ) ??
        false;
  }

  /// 删除源
  Future<void> _deleteSource(RssSource source) async {
    await ref.read(rssSourceViewModelProvider.notifier).del([source]);
    _listenSourcesStream();
  }

  /// 切换启用状态
  Future<void> _toggleEnabled(RssSource source, bool enabled) async {
    source.enabled = enabled;
    await appDb.rssSourceDao.updateRssSource(rssSource: source);
    _listenSourcesStream();
  }

  /// 跳转到编辑页面（对应原项目 Line 392-396）
  Future<void> _navigateToEdit(String? sourceUrl) async {
    final result = await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => RssSourceEditActivity(sourceUrl: sourceUrl),
      ),
    );

    if (result == true && mounted) {
      // 刷新列表
      _listenSourcesStream();
    }
  }

  // ==================== RssSourceCallback 实现 ====================

  @override
  void onEdit(RssSource source) {
    _navigateToEdit(source.sourceUrl);
  }

  @override
  void onDelete(RssSource source) {
    _deleteSource(source);
  }

  @override
  void onToggleEnabled(RssSource source) {
    _toggleEnabled(source, !source.enabled);
  }

  // ==================== 辅助方法 ====================

  /// 本地导入文件（对应原项目 Line 121-124）
  Future<void> _importLocalFile() async {
    // 定义允许的文件类型
    const XTypeGroup typeGroup = XTypeGroup(
      label: 'RSS源文件',
      extensions: ['txt', 'json'],
    );

    try {
      // 打开文件选择器
      final XFile? file = await openFile(acceptedTypeGroups: [typeGroup]);

      if (!mounted) return;

      if (file != null) {
        // 获取文件路径并显示导入对话框
        final uri = file.path;
        showDialog(
          context: context,
          builder: (context) => ImportRssSourceDialog(source: uri),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('文件选择失败: $e')));
    }
  }

  /// 导出功能（对应原项目 Line 162-169）
  Future<void> _exportSources(List<RssSource> sources) async {
    if (sources.isEmpty) return;

    try {
      // 将 sources 转换为 JSON（对应原项目 GSON.toJson(sources)）
      final jsonList = sources.map((source) => source.toJson()).toList();
      final jsonString = const JsonEncoder.withIndent('  ').convert(jsonList);

      // 保存到临时文件（对应原项目 Line 85-89）
      final tempDir = await getTemporaryDirectory();
      final file = File('${tempDir.path}/exportRssSource.json');
      await file.writeAsString(jsonString);

      if (!mounted) return;

      // 显示保存对话框（对应原项目 exportResult.launch）
      final messenger = ScaffoldMessenger.of(context);

      // 使用 file_selector 让用户选择保存位置
      const XTypeGroup typeGroup = XTypeGroup(
        label: 'JSON文件',
        extensions: ['json'],
      );

      final outputFile = await getSaveLocation(
        acceptedTypeGroups: [typeGroup],
        suggestedName: 'exportRssSource.json',
      );

      if (!mounted) return;

      if (outputFile != null) {
        // 复制文件到用户选择的位置
        final bytes = await file.readAsBytes();
        // FileSaveLocation 有 path 属性，需要创建 File 对象
        final destFile = File(outputFile.path);
        await destFile.writeAsBytes(bytes);

        messenger.showSnackBar(const SnackBar(content: Text('导出成功')));
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('导出失败: $e')));
    }
  }

  /// 分享源（对应原项目 Line 171-173）
  Future<void> _shareSources(List<RssSource> sources) async {
    if (sources.isEmpty) return;

    try {
      // 将 sources 转换为 JSON（对应原项目 GSON.toJson(sources)）
      final jsonList = sources.map((source) => source.toJson()).toList();
      final jsonString = const JsonEncoder.withIndent('  ').convert(jsonList);

      // 保存到临时文件（对应原项目 Line 85-89）
      final tempDir = await getTemporaryDirectory();
      final file = File('${tempDir.path}/shareRssSource.json');
      await file.writeAsString(jsonString);

      if (!mounted) return;

      // 分享文件（对应原项目 share(it)）
      await SharePlus.instance.share(
        ShareParams(files: [XFile(file.path)], subject: 'RSS源'),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('分享失败: $e')));
    }
  }

  /// 导入默认源（对应原项目 RssSourceViewModel.importDefault）
  Future<void> _importDefaultSources() async {
    try {
      // 读取默认源数据文件（对应原项目 Line 82-86）
      final jsonString = await DefaultAssetBundle.of(
        context,
      ).loadString('assets/defaultData/rssSources.json');

      if (!mounted) return;

      // 解析 JSON（对应原项目 GSON.fromJsonArray）
      final List<dynamic> jsonList = jsonDecode(jsonString);
      final defaultSources = jsonList
          .map((json) => RssSource.fromJson(json as Map<String, dynamic>))
          .toList();

      // 删除旧的默认源（对应原项目 Line 124）
      await appDb.rssSourceDao.deleteDefault();

      // 插入新的默认源（对应原项目 Line 125）
      await appDb.rssSourceDao.insertRssSource(rssSourcesList: defaultSources);

      if (!mounted) return;

      // 刷新列表
      _listenSourcesStream();

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('已导入默认源')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('导入默认源失败: $e')));
    }
  }
}
