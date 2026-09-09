/// 订阅源管理主页面 - 对应原项目的 RssSourceActivity.kt
library;

import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:file_selector/file_selector.dart';
import 'package:legava_flutter/data/repository/rss_source_repository.dart';
import 'package:legava_flutter/data/entities/rss_source.dart';
import 'package:legava_flutter/ui/association/import_rss_source_dialog.dart';
import 'package:legava_flutter/ui/qrcode/qrcode_result.dart';
import 'package:legava_flutter/ui/rss/source/edit/rss_source_edit_activity.dart';
import 'package:legava_flutter/ui/rss/source/manage/group_manage_dialog.dart';
import 'package:legava_flutter/ui/rss/source/manage/rss_source_adapter.dart';
import 'package:legava_flutter/ui/rss/source/manage/rss_source_view_model.dart';
import 'package:legava_flutter/ui/widget/dialog/text_dialog.dart';
import 'package:legava_flutter/ui/widget/dialog/import_url_dialog.dart';
import 'package:legava_flutter/ui/widget/recycler/drag_select_touch_helper.dart';
import 'package:legava_flutter/ui/widget/select_action_bar.dart';
import 'package:legava_flutter/utils/app_i18n.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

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
  String _currentSearchKey = '';
  bool _isSearching = false; // 搜索框是否展开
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
      stream = _repository.watchAll();
    } else if (_currentSearchKey == AppI18n.t('enabled')) {
      stream = _repository.watchEnabled();
    } else if (_currentSearchKey == AppI18n.t('disabled')) {
      stream = _repository.watchDisabled();
    } else if (_currentSearchKey == AppI18n.t('need_login')) {
      stream = _repository.watchLogin();
    } else if (_currentSearchKey == AppI18n.t('no_group')) {
      stream = _repository.watchNoGroup();
    } else if (_currentSearchKey.startsWith('group:')) {
      final group = _currentSearchKey.substring(6);
      stream = _repository.watchGroupSearch(group);
    } else {
      stream = _repository.watchSearch(_currentSearchKey);
    }

    _sourcesSubscription = stream.listen((sources) {
      if (mounted) {
        setState(() {
          _sources = sources;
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
          // 对齐原项目 app:title="@string/rss_source" (values-zh: "订阅源")
          title: Text('rss_source'.getString(context)),
          actions: [
            // 分组按钮（对应原项目 menu_group showAsAction="always"）
            PopupMenuButton<String>(
              icon: const Icon(Icons.group),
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
            // 搜索框（对应原项目 view_search.xml 嵌入 TitleBar）
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: TextField(
                controller: _searchController,
                // R.string.search_rss_source = "搜索订阅源"
                decoration: InputDecoration(
                  hintText: 'search_rss_source'.getString(context),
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
      itemCount: _sources.length,
      // 对齐原项目 activeSlideSelect()：页面打开即处于 SLIDE 选择模式
      slideSelect: true,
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
              // 拖拽手柄占位（DragSelectReorderableListView 内部
              // 已通过 SliverReorderableList + ReorderableDelayedDragStartListener
              // 统一管理长按拖拽排序，无需显式 ReorderableDragStartListener）
            ],
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // swt_enabled（对应原项目 ThemeSwitch）
              Switch(
                value: source.enabled,
                onChanged: (value) {
                  _toggleEnabled(source, value);
                },
              ),
              // iv_edit（对应原项目编辑图标按钮）
              IconButton(
                icon: const Icon(Icons.edit, size: 20),
                tooltip: 'edit'.getString(context),
                onPressed: () {
                  _navigateToEdit(source.sourceUrl);
                },
              ),
              // iv_menu_more（对应原项目更多菜单图标按钮）
              // 菜单项对应原项目 rss_source_item.xml: 置顶/置底/删除
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert, size: 20),
                tooltip: 'label_more'.getString(context),
                padding: EdgeInsets.zero,
                onSelected: (value) {
                  _onItemMenuSelected(value, source);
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
    _groupsSubscription?.cancel();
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
        showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          useSafeArea: false,
          constraints: const BoxConstraints(maxWidth: double.infinity),
          builder: (context) => const GroupManageDialog(),
        );
      case 'filter_enabled':
        // 已启用（对应原项目 menu_enabled_group）
        final label = AppI18n.t('enabled');
        _searchController.text = label;
        _listenSourcesStream(searchKey: label);
      case 'filter_disabled':
        // 已禁用（对应原项目 menu_disabled_group）
        final label = AppI18n.t('disabled');
        _searchController.text = label;
        _listenSourcesStream(searchKey: label);
      case 'filter_need_login':
        // 需要登录（对应原项目 menu_group_login）
        final label = AppI18n.t('need_login');
        _searchController.text = label;
        _listenSourcesStream(searchKey: label);
      case 'filter_no_group':
        // 无分组（对应原项目 menu_group_null -> R.string.no_group = "未分组"）
        final label = AppI18n.t('no_group');
        _searchController.text = label;
        _listenSourcesStream(searchKey: label);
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
              title: AppI18n.t('help'),
              content: mdText,
              mode: TextDialogMode.md,
            ),
          );
        } catch (e) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(AppI18n.tFormat('load_help_file_failed', [e])),
            ),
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
      showDialog(
        context: context,
        builder: (context) => ImportRssSourceDialog(source: url),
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
        // alert(titleResource = R.string.add_group) -> R.string.add_group = "添加分组"
        final selectedSources = _getSelectedSources();
        if (selectedSources.isEmpty) return;

        // 显示添加分组对话框
        final controller = TextEditingController();
        final navigator = Navigator.of(context);
        final messenger = ScaffoldMessenger.of(context);
        final titleAddGroup = AppI18n.t('add_group');
        final hintGroupName = AppI18n.t('group_name');
        final cancelText = AppI18n.t('cancel');
        final confirmText = AppI18n.t('confirm');
        final addedToGroupText = AppI18n.t('tip_added_to_group');

        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(titleAddGroup),
            content: TextField(
              controller: controller,
              // R.string.group_name = "分组名称"
              decoration: InputDecoration(hintText: hintGroupName),
            ),
            actions: [
              TextButton(
                onPressed: () => navigator.pop(),
                child: Text(cancelText),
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
                      SnackBar(content: Text(addedToGroupText)),
                    );
                  }
                },
                child: Text(confirmText),
              ),
            ],
          ),
        );
        break;

      case 'remove_group':
        // 移除分组（对应原项目 Line 159 selectionRemoveFromGroups）
        // alert(titleResource = R.string.remove_group) -> R.string.remove_group = "移除分组"
        final selectedSources = _getSelectedSources();
        if (selectedSources.isEmpty) return;

        // 显示移除分组对话框
        final controller = TextEditingController();
        final navigator = Navigator.of(context);
        final messenger = ScaffoldMessenger.of(context);
        final titleRemoveGroup = AppI18n.t('remove_group');
        final hintGroupName = AppI18n.t('group_name');
        final cancelText = AppI18n.t('cancel');
        final confirmText = AppI18n.t('confirm');
        final removedFromGroupText = AppI18n.t('tip_removed_from_group');

        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(titleRemoveGroup),
            content: TextField(
              controller: controller,
              // R.string.group_name = "分组名称"
              decoration: InputDecoration(hintText: hintGroupName),
            ),
            actions: [
              TextButton(
                onPressed: () => navigator.pop(),
                child: Text(cancelText),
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
                      SnackBar(content: Text(removedFromGroupText)),
                    );
                  }
                },
                child: Text(confirmText),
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
  /// 使用 onReorderItem 回调，newIndex 已自动调整（无需手动减 1）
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
  Future<bool> _showDeleteConfirmDialog() async {
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text('draw'.getString(context)),
            content: Text('sure_del'.getString(context)),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text('no'.getString(context)),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: Text('yes'.getString(context)),
              ),
            ],
          ),
        ) ??
        false;
  }

  /// 确认删除（对应原项目 del(source: RssSource) Line 382-390）
  /// alert(R.string.draw) { setMessage(R.string.sure_del + "\n" + source.sourceName) }
  /// R.string.draw = "提醒", R.string.sure_del = "是否确认删除？"
  Future<bool> _confirmDelete(RssSource source) async {
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text('draw'.getString(context)),
            content: Text(
              '${'sure_del'.getString(context)}\n${source.sourceName}',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text('no'.getString(context)),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: Text('yes'.getString(context)),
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

  @override
  void onToTop(RssSource source) {
    ref.read(rssSourceViewModelProvider.notifier).topSource([source]);
    _listenSourcesStream();
  }

  @override
  void onToBottom(RssSource source) {
    ref.read(rssSourceViewModelProvider.notifier).bottomSource([source]);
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
        showDialog(
          context: context,
          builder: (context) => ImportRssSourceDialog(source: uri),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppI18n.tFormat('file_select_failed_arg', [e]))),
      );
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppI18n.tFormat('export_failed_arg', [e]))),
      );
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppI18n.tFormat('share_failed_with_arg', [e]))),
      );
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
        SnackBar(
          content: Text(
            AppI18n.tFormat('tip_import_default_source_failed_with_arg', [e]),
          ),
        ),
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
