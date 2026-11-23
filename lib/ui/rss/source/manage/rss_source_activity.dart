/// 订阅源管理主页面 - 对应原项目的 RssSourceActivity.kt
library;

import 'package:legava/generated/i18n_keys.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:legava/data/repository/rss_source_repository.dart';
import 'package:legava/helpers/default_data.dart';
import 'package:legava/data/entities/rss_source.dart';
import 'package:legava/ui/association/import_rss_source_dialog.dart';
import 'package:legava/ui/qrcode/qrcode_result.dart';
import 'package:legava/ui/rss/source/edit/rss_source_edit_activity.dart';
import 'package:legava/ui/rss/source/manage/group_manage_dialog.dart';
import 'package:legava/ui/rss/source/manage/rss_source_adapter.dart';
import 'package:legava/ui/rss/source/manage/rss_source_sort.dart';
import 'package:legava/ui/rss/source/manage/rss_source_view_model.dart';
import 'package:legava/ui/widget/dialog/text_dialog.dart';
import 'package:legava/ui/widget/popup_action.dart';
import 'package:legava/ui/widget/dialog/import_url_dialog.dart';
import 'package:legava/ui/widget/recycler/drag_select_touch_helper.dart';
import 'package:legava/ui/widget/select_action_bar.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

part 'rss_source_activity_parts.dart';

/// 订阅源管理主页面
class RssSourceActivity extends ConsumerStatefulWidget {
  const RssSourceActivity({super.key});

  @override
  ConsumerState<RssSourceActivity> createState() => _RssSourceActivityState();
}

class _RssSourceActivityState extends ConsumerState<RssSourceActivity>
    implements RssSourceCallback {
  final _searchController = TextEditingController();

  /// 订阅源仓储（命名为 _repository 以避开已存在的 _sources 列表字段）
  final RssSourceRepository _repository = RssSourceRepository();

  List<RssSource> _sources = [];
  Set<String> _selectedSourceUrls = {}; // 选中的源URL集合（使用sourceUrl作为唯一标识）
  // 原项目默认进入选择模式（dragSelectTouchHelper.activeSlideSelect()），
  // SelectActionBar 始终显示，因此不需要选择模式状态字段
  StreamSubscription<List<RssSource>>? _sourcesSubscription;

  /// 流返回的原始数据；搜索词与分组过滤都在视图层叠加，互不覆盖。
  List<RssSource> _allSources = [];
  String _searchKey = ''; // 搜索框关键词
  String _filterKey = ''; // 分组/状态过滤（语义 key，不用译文，避免随语言变化）
  bool _isSearching = false; // 搜索框是否展开
  RssSourceSort _sortType = RssSourceSort.custom; // 视图排序，不写回 customOrder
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
    unawaited(_sourcesSubscription?.cancel());
    unawaited(_groupsSubscription?.cancel());
    _searchController.dispose();
    super.dispose();
  }

  /// 只订阅分组/状态过滤对应的流；搜索词在 [_applySearchAndSort] 里叠加，
  /// 因此「分组过滤 + 关键词搜索」可以同时生效。
  void _listenSourcesStream() {
    unawaited(_sourcesSubscription?.cancel());

    final stream = switch (_filterKey) {
      'enabled' => _repository.watchEnabled(),
      'disabled' => _repository.watchDisabled(),
      'need_login' => _repository.watchLogin(),
      'no_group' => _repository.watchNoGroup(),
      final key when key.startsWith('group:') => _repository.watchGroupSearch(
        key.substring(6),
      ),
      _ => _repository.watchAll(),
    };

    _sourcesSubscription = stream.listen((sources) {
      if (!mounted) return;
      setState(() {
        _allSources = sources;
        _sources = _applySearchAndSort(sources);
      });
    });
  }

  /// 关键词匹配字段与上游 RssSourceDao 一致：名称/URL/分组/备注。
  List<RssSource> _applySearchAndSort(List<RssSource> data) {
    if (_searchKey.isEmpty) return _sortSources(data);
    final key = _searchKey.toLowerCase();
    return _sortSources(
      data.where((source) {
        return source.sourceName.toLowerCase().contains(key) ||
            source.sourceUrl.toLowerCase().contains(key) ||
            (source.sourceGroup?.toLowerCase().contains(key) ?? false) ||
            (source.sourceComment?.toLowerCase().contains(key) ?? false);
      }).toList(),
    );
  }

  void _setSearchKey(String value) {
    final normalized = value.trim();
    if (normalized == _searchKey) return;
    setState(() {
      _searchKey = normalized;
      _sources = _applySearchAndSort(_allSources);
    });
  }

  void _closeSearch() {
    _searchController.clear();
    setState(() {
      _isSearching = false;
      _searchKey = '';
      _sources = _applySearchAndSort(_allSources);
    });
  }

  /// 视图排序：不写回 customOrder，置顶/置底与拖拽仍走手动序。
  List<RssSource> _sortSources(List<RssSource> data) =>
      sortRssSources(data, _sortType, _sortAscending);

  void _handleSortAction(String value) {
    if (value == 'sort_desc') {
      setState(() {
        _sortAscending = !_sortAscending;
        _sources = _applySearchAndSort(_allSources);
      });
      return;
    }
    if (!value.startsWith('sort_')) return;
    final name = value.substring(5);
    final sort = RssSourceSort.values.firstWhere(
      (item) => item.name == name,
      orElse: () => RssSourceSort.custom,
    );
    setState(() {
      _sortType = sort;
      _sources = _applySearchAndSort(_allSources);
    });
  }

  String _sortLabel(RssSourceSort sort) => switch (sort) {
    RssSourceSort.custom => 'bookshelf_px_3'.getString(context),
    RssSourceSort.name => 'sort_by_name'.getString(context),
    RssSourceSort.url => 'url_sort'.getString(context),
    RssSourceSort.update => 'sort_by_lastUpdateTime'.getString(context),
    RssSourceSort.enable => 'enabled_status_sort'.getString(context),
  };

  void _setFilterKey(String key) {
    if (key == _filterKey) return;
    setState(() => _filterKey = key);
    _listenSourcesStream();
  }

  String _filterLabel(String key) => switch (key) {
    'enabled' => AppI18n.t('enabled'),
    'disabled' => AppI18n.t('disabled'),
    'need_login' => AppI18n.t('need_login'),
    'no_group' => AppI18n.t('no_group'),
    final value when value.startsWith('group:') => value.substring(6),
    _ => '',
  };

  /// 搜索模式 AppBar（对齐书源页 SearchView 的交互）。
  AppBar _buildSearchAppBar(BuildContext context, Color foreground) {
    return AppBar(
      leading: IconButton(
        icon: const Icon(Icons.arrow_back),
        tooltip: 'cancel'.getString(context),
        onPressed: _closeSearch,
      ),
      title: TextField(
        controller: _searchController,
        autofocus: true,
        style: TextStyle(color: foreground),
        cursorColor: foreground,
        decoration: InputDecoration(
          hintText: 'search_rss_source'.getString(context),
          hintStyle: TextStyle(color: foreground.withValues(alpha: 0.7)),
          border: InputBorder.none,
          // 清除按钮放在输入框内，且用 ValueListenableBuilder 驱动：
          // 直接读 controller.text 在输入时不会触发 rebuild。
          suffixIcon: ValueListenableBuilder<TextEditingValue>(
            valueListenable: _searchController,
            builder: (context, value, _) {
              if (value.text.isEmpty) return const SizedBox.shrink();
              return IconButton(
                icon: const Icon(Icons.close, size: 18),
                color: foreground.withValues(alpha: 0.8),
                tooltip: 'cancel'.getString(context),
                onPressed: () {
                  _searchController.clear();
                  _setSearchKey('');
                },
              );
            },
          ),
        ),
        onChanged: _setSearchKey,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appBarForeground =
        Theme.of(context).appBarTheme.foregroundColor ??
        Theme.of(context).colorScheme.onSurface;
    return PopScope(
      canPop: !_isSearching && _filterKey.isEmpty,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        // 返回键逐层退出：先关搜索，再清分组过滤，最后才退出页面。
        if (_isSearching) {
          _closeSearch();
        } else if (_filterKey.isNotEmpty) {
          _setFilterKey('');
        }
      },
      child: Scaffold(
        // 搜索模式用独立 AppBar（对齐书源页 SearchView），搜索框不再常驻 body。
        appBar: _isSearching
            ? _buildSearchAppBar(context, appBarForeground)
            : AppBar(
                title: Text('rss_source_manage'.getString(context)),
                actions: [
                  // 搜索入口（对应书源页 menu_search）
                  IconButton(
                    icon: const Icon(Icons.search),
                    tooltip: 'search'.getString(context),
                    onPressed: () {
                      setState(() => _isSearching = true);
                    },
                  ),
                  // 视图排序（本端增强，对齐书源页交互）；不写回 customOrder。
                  PopupMenuButton<String>(
                    icon: const Icon(Icons.sort),
                    iconColor: Theme.of(context).appBarTheme.foregroundColor,
                    tooltip: 'sort'.getString(context),
                    onSelected: _handleSortAction,
                    itemBuilder: (context) => [
                      AccentCheckedPopupMenuItem<String>(
                        value: 'sort_desc',
                        checked: !_sortAscending,
                        label: 'descending_order'.getString(context),
                      ),
                      const PopupMenuDivider(),
                      ...RssSourceSort.values.map(
                        (sort) => AccentCheckedPopupMenuItem<String>(
                          value: 'sort_${sort.name}',
                          checked: _sortType == sort,
                          label: _sortLabel(sort),
                        ),
                      ),
                    ],
                  ),
                  // 分组按钮（对应原项目 menu_group showAsAction="always"）
                  PopupMenuButton<String>(
                    // 必须显式指定图标色：PopupMenuButton 不会继承 AppBar 的
                    // iconTheme，同排 IconButton 正常而它退回默认黑。
                    // 且传了 icon 时 iconColor 会被忽略，故直接给 Icon 上色。
                    icon: Icon(
                      Icons.group,
                      color: Theme.of(context).appBarTheme.foregroundColor,
                    ),
                    iconColor: Theme.of(context).appBarTheme.foregroundColor,
                    tooltip: 'group'.getString(context),
                    onSelected: _handleGroupAction,
                    itemBuilder: (context) => [
                      // 分组管理（对应原项目 menu_group_manage -> R.string.group_manage = "分组管理"）
                      PopupMenuItem(
                        value: 'group_manage',
                        child: Text('group_manage'.getString(context)),
                      ),
                      const PopupMenuDivider(),
                      // 固定分组过滤（对应原项目菜单中的分组子菜单）
                      // R.string.enabled = "已启用"
                      PopupMenuItem(
                        value: 'filter_enabled',
                        child: Text('enabled'.getString(context)),
                      ),
                      // R.string.disabled = "已禁用"
                      PopupMenuItem(
                        value: 'filter_disabled',
                        child: Text('disabled'.getString(context)),
                      ),
                      // R.string.need_login = "需要登录"
                      PopupMenuItem(
                        value: 'filter_need_login',
                        child: Text('need_login'.getString(context)),
                      ),
                      // R.string.no_group = "未分组"
                      PopupMenuItem(
                        value: 'filter_no_group',
                        child: Text('no_group'.getString(context)),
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
                    // 同排 IconButton 会继承 AppBar 前景色，PopupMenuButton 不会，
                    // 不显式指定会退回默认黑
                    iconColor: Theme.of(context).appBarTheme.foregroundColor,
                    onSelected: _onMenuSelected,
                    itemBuilder: (context) => [
                      // R.string.add_rss_source = "新建订阅源"
                      PopupMenuItem(
                        value: 'add',
                        child: Text('add_rss_source'.getString(context)),
                      ),
                      // R.string.import_local = "本地导入"
                      PopupMenuItem(
                        value: 'import_local',
                        child: Text('import_local'.getString(context)),
                      ),
                      // R.string.import_on_line = "网络导入"
                      PopupMenuItem(
                        value: 'import_online',
                        child: Text('import_on_line'.getString(context)),
                      ),
                      // R.string.import_by_qr_code = "二维码导入"
                      PopupMenuItem(
                        value: 'import_qr',
                        child: Text('import_by_qr_code'.getString(context)),
                      ),
                      // R.string.import_default_rule = "导入默认规则"
                      PopupMenuItem(
                        value: 'import_default',
                        child: Text('import_default_rule'.getString(context)),
                      ),
                      // R.string.help = "帮助"
                      PopupMenuItem(
                        value: 'help',
                        child: Text('help'.getString(context)),
                      ),
                    ],
                  ),
                ],
              ),
        body: Column(
          children: [
            // 过滤态常驻标识：搜索与分组过滤叠加后，用户要能分辨
            // 「这是筛选结果」还是「源丢了」，并一键清除过滤。
            if (_filterKey.isNotEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${_filterLabel(_filterKey)}'
                        '${_searchKey.isEmpty ? '' : ' · $_searchKey'}',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 18),
                      tooltip: 'cancel'.getString(context),
                      onPressed: () => _setFilterKey(''),
                    ),
                  ],
                ),
              ),
            // 源列表（对应原项目 Line 180-193）
            Expanded(
              child: _sources.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          // R.string.rss_source_empty = "RSS 源目前为空！"
                          'rss_source_empty'.getString(context),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Theme.of(context).textTheme.bodyMedium?.color
                                ?.withValues(alpha: 0.54),
                          ),
                        ),
                      ),
                    )
                  : _buildSelectionListView(),
            ),
            // 选择操作栏（对应原项目 activity_rss_source.xml SelectActionBar）
            // 原项目 SelectActionBar 始终显示（dragSelectTouchHelper.activeSlideSelect()）
            _buildSelectActionBar(),
          ],
        ),
        // 原项目无 FAB，添加功能通过菜单项 menu_add 触发
      ),
    );
  }

  /// 构建源列表（合并选择模式 + 拖拽排序）
  /// 对应原项目 RssSourceActivity.initRecyclerView:
  ///   - DragSelectTouchHelper.activeSlideSelect() 默认进入选择模式（checkbox 始终显示）
  ///   - ItemTouchHelper.isCanDrag = true 支持长按拖拽排序
  /// 列表项布局对应原项目 item_rss_source.xml：
  ///   cb_source(CheckBox+名称+分组) + swt_enabled(开关) + iv_edit(编辑) + iv_menu_more(更多菜单)
  ///
  /// 使用 DragSelectReorderableListView（方案 A）实现拖拽多选 + 拖拽排序协作：
  /// - 长按 item（延迟 500ms）→ ReorderableDelayedDragStartListener 触发排序
  /// - 在已选中项的滑动区域内拖动 → 触发区间多选
  Widget _buildSelectionListView() {
    return DragSelectReorderableListView(
      // 对齐上游书源页 isCanDrag：只有手动排序才允许拖拽写 customOrder，
      // 否则视图排序会把拖拽结果立刻排回去，还污染手动序。
      reorderEnabled: _sortType == RssSourceSort.custom,
      // 与书源页一致的区域分离：长按 item 主体进入多选，只有手柄触发排序。
      // 之前用默认的整项 ReorderableDelayedDragStartListener，长按会同时
      // 命中拖拽与多选两条手势路径，render tree 索引定位错乱导致空指针。
      useExternalDragHandle: true,
      config: const DragSelectConfig(slideAreaLeft: 16),
      itemCount: _sources.length,
      callback: _RssSourceDragSelectCallback(
        sources: _sources,
        onSelectChange: _handleSelectChange,
      ),
      selectedIndices: _getSelectedIndices(),
      onReorder: _onReorderItem,
      keyBuilder: (index) => ValueKey(_sources[index].sourceUrl),
      itemBuilder: (context, index) {
        final source = _sources[index];
        final isSelected = _selectedSourceUrls.contains(source.sourceUrl);

        return ListTile(
          selected: isSelected,
          title: Text(source.getDisplayNameGroup()),
          leading: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // cb_source（对应原项目 ThemeCheckBox）
              Checkbox(
                value: isSelected,
                onChanged: (value) {
                  _handleSelectChange(index, value ?? false);
                },
              ),
              // 外部拖拽手柄：useExternalDragHandle=true 时由 item 自行在
              // 手柄区域嵌入监听器，与书源页一致；长按其余区域进入多选。
              if (_sortType == RssSourceSort.custom)
                ReorderableDragStartListener(
                  index: index,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 4),
                    child: Icon(Icons.drag_indicator, size: 20),
                  ),
                ),
            ],
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // swt_enabled（对应原项目 ThemeSwitch）
              Switch(
                value: source.enabled,
                onChanged: (value) {
                  unawaited(_toggleEnabled(source, value));
                },
              ),
              // iv_edit（对应原项目编辑图标按钮）
              IconButton(
                icon: const Icon(Icons.edit, size: 20),
                tooltip: 'edit'.getString(context),
                onPressed: () {
                  unawaited(_navigateToEdit(source.sourceUrl));
                },
              ),
              // iv_menu_more（对应原项目更多菜单图标按钮）
              // 菜单项对应原项目 rss_source_item.xml: 置顶/置底/删除
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert, size: 20),
                tooltip: 'label_more'.getString(context),
                padding: EdgeInsets.zero,
                onSelected: (value) {
                  unawaited(_onItemMenuSelected(value, source));
                },
                itemBuilder: (context) => [
                  // R.string.to_top = "置顶"
                  PopupMenuItem(
                    value: 'top',
                    child: Text('to_top'.getString(context)),
                  ),
                  // R.string.to_bottom = "置底"
                  PopupMenuItem(
                    value: 'bottom',
                    child: Text('to_bottom'.getString(context)),
                  ),
                  // R.string.delete = "删除"
                  PopupMenuItem(
                    value: 'del',
                    child: Text('delete'.getString(context)),
                  ),
                ],
              ),
            ],
          ),
          onTap: () {
            _toggleSelection(source.sourceUrl);
          },
          // 原项目无 onLongPress（菜单通过 iv_menu_more 按钮触发）
        );
      },
    );
  }

  /// 获取已选中项的索引集合（将 `Set<String>` 转换为 `Set<int>`）
  Set<int> _getSelectedIndices() {
    final indices = <int>{};
    for (var i = 0; i < _sources.length; i++) {
      if (_selectedSourceUrls.contains(_sources[i].sourceUrl)) {
        indices.add(i);
      }
    }
    return indices;
  }

  /// 处理拖拽选择变化（由 DragSelectReorderableListView 调用）
  /// 对齐原项目 RssSourceAdapter.updateSelectState
  void _handleSelectChange(int index, bool selected) {
    if (index < 0 || index >= _sources.length) return;
    final sourceUrl = _sources[index].sourceUrl;
    setState(() {
      if (selected) {
        _selectedSourceUrls.add(sourceUrl);
      } else {
        _selectedSourceUrls.remove(sourceUrl);
      }
    });
  }

  /// 构建选择操作栏（对应原项目 activity_rss_source.xml SelectActionBar）
  /// 复用项目已有的 SelectActionBar widget（lib/ui/widget/select_action_bar.dart）
  /// - mainActionText: R.string.delete = "删除"
  /// - actions: R.menu.rss_source_sel 菜单项
  /// - 背景色由 widget 内部使用 context.bottomBackground（对齐铁律）
  Widget _buildSelectActionBar() {
    return SelectActionBar(
      selectCount: _selectedSourceUrls.length,
      allCount: _sources.length,
      // R.string.delete = "删除"
      mainActionText: 'delete'.getString(context),
      // 对应原项目 R.menu.rss_source_sel
      actions: [
        // R.string.enable_selection = "启用所选"
        PopupMenuItem(
          value: 'enable',
          child: Text('enable_selection'.getString(context)),
        ),
        // R.string.disable_selection = "禁用所选"
        PopupMenuItem(
          value: 'disable',
          child: Text('disable_selection'.getString(context)),
        ),
        // R.string.add_group = "添加分组"
        PopupMenuItem(
          value: 'add_group',
          child: Text('add_group'.getString(context)),
        ),
        // R.string.remove_group = "移除分组"
        PopupMenuItem(
          value: 'remove_group',
          child: Text('remove_group'.getString(context)),
        ),
        // R.string.selection_to_top = "置顶所选"
        PopupMenuItem(
          value: 'top',
          child: Text('selection_to_top'.getString(context)),
        ),
        // R.string.selection_to_bottom = "置底所选"
        PopupMenuItem(
          value: 'bottom',
          child: Text('selection_to_bottom'.getString(context)),
        ),
        // R.string.export_selection = "导出所选"
        PopupMenuItem(
          value: 'export',
          child: Text('export_selection'.getString(context)),
        ),
        // R.string.share_selected_source = "分享选中源"
        PopupMenuItem(
          value: 'share',
          child: Text('share_selected_source'.getString(context)),
        ),
        // R.string.check_selected_interval = "选中所选区间"
        PopupMenuItem(
          value: 'check_interval',
          child: Text('check_selected_interval'.getString(context)),
        ),
      ],
      onActionSelected: _onSelectionMenuSelected,
      callback: SelectActionBarCallback(
        onSelectAll: (selectAll) {
          // 对应原项目 selectAll(): selectAll=true 调用 adapter.selectAll(), false 调用 revertSelection()
          if (selectAll) {
            _selectAll();
          } else {
            _revertSelection();
          }
        },
        onRevertSelection: _revertSelection,
        // 对应原项目 onClickSelectBarMainAction() -> delSourceDialog()
        onClickSelectBarMainAction: _deleteSelected,
      ),
    );
  }

  /// 监听分组列表数据变化（对应原项目 initGroupFlow）
  void _listenGroupsStream() {
    unawaited(_groupsSubscription?.cancel());
    _groupsSubscription = _repository.watchGroups().listen((groups) {
      if (mounted) {
        setState(() {
          _groups = groups;
        });
      }
    });
  }

  /// 处理分组菜单操作（对应原项目 menu_group 子菜单）
  void _handleGroupAction(String action) {
    switch (action) {
      case 'group_manage':
        // 分组管理（对应原项目 menu_group_manage）
        // 原项目使用 DialogFragment，Flutter 改用 showModalBottomSheet + DraggableScrollableSheet
        // 对齐项目规范：半屏可拖拽弹窗
        unawaited(
          showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            constraints: const BoxConstraints(),
            builder: (context) => const GroupManageDialog(),
          ),
        );
      case 'filter_enabled':
        // 已启用（对应原项目 menu_enabled_group）
        _setFilterKey('enabled');
      case 'filter_disabled':
        // 已禁用（对应原项目 menu_disabled_group）
        _setFilterKey('disabled');
      case 'filter_need_login':
        // 需要登录（对应原项目 menu_group_login）
        _setFilterKey('need_login');
      case 'filter_no_group':
        // 无分组（对应原项目 menu_group_null -> R.string.no_group = "未分组"）
        _setFilterKey('no_group');
      default:
        // 动态分组（对应原项目 source_group）
        if (action.startsWith('filter_group:')) {
          _setFilterKey(action.substring(6));
        }
    }
  }

  /// 菜单选择处理（对应原项目 Line 118-152）
  Future<void> _onMenuSelected(String value) async {
    switch (value) {
      case 'add':
        // 添加（对应原项目 menu_add）
        unawaited(_navigateToEdit(null));
        break;

      case 'import_local':
        // 本地导入（对应原项目 Line 121-124）
        await _importLocalFile();
        break;

      case 'import_online':
        // 在线导入（对应原项目 Line 126, 350-380）
        unawaited(_showImportOnlineDialog());
        break;

      case 'import_qr':
        // 二维码导入（对应原项目 Line 127）
        final result = await QrCodeResult.launch(context);
        if (!mounted) return;
        if (result != null && result.isNotEmpty) {
          unawaited(
            showDialog(
              context: context,
              builder: (context) => ImportRssSourceDialog(source: result),
            ),
          );
        }
        break;

      case 'import_default':
        // 导入默认（对应原项目 Line 129）
        await _importDefaultSources();
        break;

      case 'help':
        // 显示帮助（对应原项目 Line 146）
        try {
          final mdText = await DefaultAssetBundle.of(context)
              .loadString('assets/web/help/md/SourceMRssHelp.md');
          if (!mounted) return;
          unawaited(
            showDialog(
              context: context,
              builder: (context) => TextDialog(
                title: AppI18n.t('help'),
                content: mdText,
                mode: TextDialogMode.md,
              ),
            ),
          );
        } catch (e) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(I18nFmt.loadHelpFileFailed(e))),
          );
        }
        break;
    }
  }

  /// 显示网络导入对话框（对应原项目 Line 350-380）
  /// alert(titleResource = R.string.import_on_line)
  /// R.string.import_on_line = "网络导入"
  Future<void> _showImportOnlineDialog() async {
    final url = await showDialog<String>(
      context: context,
      builder: (dialogContext) => ImportUrlDialog(
        title: AppI18n.t('import_on_line'),
        hintText: AppI18n.t('tip_input_url'),
        cacheKey: 'rssSourceRecordKey',
      ),
    );

    if (!mounted) return;

    if (url != null && url.isNotEmpty) {
      unawaited(
        showDialog(
          context: context,
          builder: (context) => ImportRssSourceDialog(source: url),
        ),
      );
    }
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
        // 添加分组（对应原项目 Line 158 selectionAddToGroups）
        final selectedSources = _getSelectedSources();
        if (selectedSources.isEmpty) return;
        unawaited(
          _showAddGroupDialogImpl(
            state: this,
            selectedSources: selectedSources,
          ),
        );
        break;

      case 'remove_group':
        // 移除分组（对应原项目 Line 159 selectionRemoveFromGroups）
        final selectedSources = _getSelectedSources();
        if (selectedSources.isEmpty) return;
        unawaited(
          _showRemoveGroupDialogImpl(
            state: this,
            selectedSources: selectedSources,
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
  /// 使用 onReorderItem 回调，newIndex 已自动调整（无需手动减 1）
  Future<void> _onReorderItem(int oldIndex, int newIndex) async {
    // 双保险：UI 已按 reorderEnabled 禁用，这里再挡一层避免误写 customOrder。
    if (_sortType != RssSourceSort.custom) return;
    final source = _sources.removeAt(oldIndex);
    _sources.insert(newIndex, source);

    // 更新 customOrder 并保存
    for (var i = 0; i < _sources.length; i++) {
      _sources[i].customOrder = i;
    }
    await ref.read(rssSourceViewModelProvider.notifier).update(_sources);
    setState(() {});
  }

  /// 列表项更多菜单选择处理（对应原项目 RssSourceAdapter.showMenu）
  /// 菜单项对应原项目 rss_source_item.xml：置顶、置底、删除
  Future<void> _onItemMenuSelected(String value, RssSource source) async {
    switch (value) {
      case 'top':
        // 对应原项目 menu_top -> callBack.toTop(source)
        await ref.read(rssSourceViewModelProvider.notifier).topSource([source]);
        _listenSourcesStream();
      case 'bottom':
        // 对应原项目 menu_bottom -> callBack.toBottom(source)
        await ref.read(rssSourceViewModelProvider.notifier).bottomSource([
          source,
        ]);
        _listenSourcesStream();
      case 'del':
        // 对应原项目 menu_del -> callBack.del(source)
        // del(source) 显示确认对话框（title="提醒", message="是否确认删除？\nXXX"）
        final confirmed = await _confirmDelete(source);
        if (!confirmed || !mounted) return;
        await _deleteSource(source);
    }
  }

  /// 切换选中状态
  void _toggleSelection(String sourceUrl) {
    setState(() {
      if (_selectedSourceUrls.contains(sourceUrl)) {
        _selectedSourceUrls.remove(sourceUrl);
      } else {
        _selectedSourceUrls.add(sourceUrl);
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

  /// 删除选中（对应原项目 onClickSelectBarMainAction() -> delSourceDialog()）
  /// delSourceDialog 显示确认对话框（title="提醒", message="是否确认删除？"）
  Future<void> _deleteSelected() async {
    final selectedSources = _getSelectedSources();
    if (selectedSources.isEmpty) return;

    final confirmed = await _showDeleteConfirmDialog();
    if (!confirmed || !mounted) return;

    await ref.read(rssSourceViewModelProvider.notifier).del(selectedSources);
    setState(() {
      _selectedSourceUrls.clear();
    });
    _listenSourcesStream();
  }

  /// 显示删除确认对话框（对应原项目 delSourceDialog()）
  /// alert(titleResource = R.string.draw, messageResource = R.string.sure_del)
  /// R.string.draw = "提醒", R.string.sure_del = "是否确认删除？"
  Future<bool> _showDeleteConfirmDialog() =>
      _showDeleteConfirmDialogImpl(context: context);

  /// 确认删除（对应原项目 del(source: RssSource) Line 382-390）
  /// alert(R.string.draw) { setMessage(R.string.sure_del + "\n" + source.sourceName) }
  /// R.string.draw = "提醒", R.string.sure_del = "是否确认删除？"
  Future<bool> _confirmDelete(RssSource source) =>
      _confirmDeleteImpl(context: context, source: source);

  /// 删除源
  Future<void> _deleteSource(RssSource source) async {
    await ref.read(rssSourceViewModelProvider.notifier).del([source]);
    _listenSourcesStream();
  }

  /// 切换启用状态
  Future<void> _toggleEnabled(RssSource source, bool enabled) async {
    source.enabled = enabled;
    await _repository.update(rssSource: source);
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
    unawaited(_navigateToEdit(source.sourceUrl));
  }

  @override
  void onDelete(RssSource source) {
    unawaited(_deleteSource(source));
  }

  @override
  void onToggleEnabled(RssSource source) {
    unawaited(_toggleEnabled(source, !source.enabled));
  }

  @override
  void onToTop(RssSource source) {
    unawaited(
      ref.read(rssSourceViewModelProvider.notifier).topSource([source]),
    );
    _listenSourcesStream();
  }

  @override
  void onToBottom(RssSource source) {
    unawaited(
      ref.read(rssSourceViewModelProvider.notifier).bottomSource([source]),
    );
    _listenSourcesStream();
  }

  // ==================== 辅助方法 ====================

  /// 本地导入文件（对应原项目 Line 121-124）
  Future<void> _importLocalFile() async {
    // 定义允许的文件类型
    final XTypeGroup typeGroup = XTypeGroup(
      label: AppI18n.t('label_rss_source_file'),
      extensions: ['txt', 'json'],
    );

    try {
      // 打开文件选择器
      final XFile? file = await openFile(acceptedTypeGroups: [typeGroup]);

      if (!mounted) return;

      if (file != null) {
        // 获取文件路径并显示导入对话框
        final uri = file.path;
        unawaited(
          showDialog(
            context: context,
            builder: (context) => ImportRssSourceDialog(source: uri),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(I18nFmt.fileSelectFailedArg(e))));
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
      final XTypeGroup typeGroup = XTypeGroup(
        label: AppI18n.t('label_json_file'),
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

        messenger.showSnackBar(
          SnackBar(content: Text(AppI18n.t('export_success'))),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(I18nFmt.exportFailedArg(e))));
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
        ShareParams(
          files: [XFile(file.path)],
          subject: AppI18n.t('rss_source'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(I18nFmt.shareFailedWithArg(e))));
    }
  }

  /// 导入默认源（对应原项目 RssSourceViewModel.importDefault）
  ///
  /// 默认源优先走网络两级获取（索引地址 -> 默认源链接 -> 订阅源数据，见
  /// [DefaultData.defaultRssSourceIndexUrl]）；索引未配置或网络失败时回退到
  /// 随包内置的 assets/defaultData/rssSources.json，与上游行为一致。
  Future<void> _importDefaultSources() async {
    try {
      final result = await DefaultData.fetchDefaultRssSources();

      if (!mounted) return;

      // 第一级获取（索引地址）失败 / 内容为空 / 未配置 —— 提示确切原因，
      // 而不是笼统的「暂无默认源」，否则无法判断是没配置还是网络问题。
      if (result.hasError) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(AppI18n.t(result.errorKey!))));
        return;
      }

      final defaultSources = result.sources;
      if (defaultSources.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppI18n.t('tip_no_default_source'))),
        );
        return;
      }

      // 删除旧的默认源（对应原项目 Line 124）
      await _repository.deleteDefault();

      // 插入新的默认源（对应原项目 Line 125）
      await _repository.insert(rssSourcesList: defaultSources);

      if (!mounted) return;

      // 刷新列表
      _listenSourcesStream();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppI18n.t('tip_imported_default_source'))),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(I18nFmt.tipImportDefaultSourceFailedWithArg(e))),
      );
    }
  }
}

/// 订阅源拖拽选择回调（对齐原项目 RssSourceAdapter.dragSelectCallback）
///
/// 使用 DragSelectMode.toggleAndReverse 模式（DragSelectConfig 默认值），
/// 对应原项目 `Mode.ToggleAndReverse`。选中状态由 _RssSourceActivityState 维护。
class _RssSourceDragSelectCallback extends DragSelectCallback {
  final List<RssSource> sources;
  final void Function(int index, bool selected) _onSelectChange;

  _RssSourceDragSelectCallback({
    required this.sources,
    required this._onSelectChange,
  });

  @override
  bool isIndexSelectable(int index) => index >= 0 && index < sources.length;

  @override
  void onSelectChange(int index, bool selected) =>
      _onSelectChange(index, selected);
}
