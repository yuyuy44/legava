import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_selector/file_selector.dart'; // 文件选择器
import 'package:share_plus/share_plus.dart'; // 分享
import 'package:legava_flutter/ui/widget/dialog/import_url_dialog.dart'; // 导入URL对话框
import 'package:legava_flutter/ui/widget/dialog/text_dialog.dart'; // TextDialog
import 'package:legava_flutter/ui/widget/popup_action.dart'; // AccentCheckedPopupMenuItem
import 'package:legava_flutter/ui/widget/recycler/drag_select_touch_helper.dart'; // DragSelectReorderableListView
import 'package:legava_flutter/helpers/config/local_config.dart'; // LocalConfig
import 'book_source_view_model.dart';
import 'book_source_sort.dart';
import '../edit/book_source_edit_activity.dart'; // 书源编辑页面
import 'package:legava_flutter/ui/association/import_book_source_dialog.dart'; // 导入书源对话框
import 'package:legava_flutter/data/app_database.dart'; // appDb
import 'group_manage_dialog.dart'; // 分组管理对话框
import 'package:legava_flutter/models/check_source.dart'; // CheckSource
import 'package:legava_flutter/services/check_source_service.dart'; // checkSourceService
import '../debug/book_source_debug_activity.dart'; // 书源调试页面
import 'book_source_adapter.dart'; // BookSourceItem
import 'package:legava_flutter/ui/login/source_login_activity.dart'; // 书源登录
import 'package:legava_flutter/ui/book/search/search_scope.dart'; // SearchScope
import 'package:legava_flutter/ui/book/search/book_search_activity.dart'; // SearchScreen
import 'package:legava_flutter/data/entities/book_source_part.dart'; // BookSourcePart
import 'package:legava_flutter/ui/qrcode/qrcode_result.dart'; // QrCodeResult
import 'package:legava_flutter/ui/config/check_source_config_dialog.dart'; // CheckSourceConfigDialog
import 'package:legava_flutter/models/debug.dart';
import 'package:legava_flutter/utils/app_i18n.dart';
import 'package:flutter_localization/flutter_localization.dart'; // Debug

/// 书源管理界面 - 对应原 Android 项目的 BookSourceActivity.kt
class BookSourceManageScreen extends ConsumerStatefulWidget {
  const BookSourceManageScreen({super.key});

  @override
  ConsumerState<BookSourceManageScreen> createState() =>
      _BookSourceManageScreenState();
}

class _BookSourceManageScreenState
    extends ConsumerState<BookSourceManageScreen> {
  /// 搜索控制器
  final _searchController = TextEditingController();

  /// 是否显示搜索栏
  bool _showSearchBar = false;

  @override
  void initState() {
    super.initState();
    // 恢复校验（对应原项目 resumeCheckSource Line 530-537）
    _resumeCheckSource();
    // 首次帮助提示（对应原项目 Line 154-156: if (!LocalConfig.bookSourcesHelpVersionIsLast) showHelp("SourceMBookHelp")）
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!LocalConfig.bookSourcesHelpVersionIsLast) {
        _showHelp();
      }
    });
  }

  @override
  void dispose() {
    // CheckSourceService 是 App 级单例，而 onProgress/onComplete 是 static 字段。
    // 若不在页面销毁时解绑，闭包会一直持有本页的 BuildContext / State / WidgetRef，
    // 造成整棵页面子树无法被 GC。校验任务本身由服务继续持有，不受解绑影响。
    CheckSourceService.onProgress = null;
    CheckSourceService.onComplete = null;
    _searchController.dispose();
    super.dispose();
  }

  /// 恢复校验（对应原项目 resumeCheckSource Line 530-537）
  void _resumeCheckSource() {
    if (!Debug.isChecking) return;
    checkSourceService.resume();
  }

  @override
  Widget build(BuildContext context) {
    final notifier = ref.watch(bookSourceManageProvider.notifier);
    final state = ref.watch(bookSourceManageProvider);

    // 使用 PopScope 拦截返回键（对应原项目 finish Line 765-771）
    return PopScope(
      canPop: !_showSearchBar,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        // 搜索状态下按返回清空搜索（对应原项目 searchView.setQuery("", true)）
        if (_showSearchBar) {
          _searchController.clear();
          notifier.setSearchKey('');
          setState(() {
            _showSearchBar = false;
          });
        }
      },
      child: Scaffold(
        appBar: _buildAppBar(context, state, notifier, ref),
        body: _buildBody(context, state, notifier),
        // 原项目无 FAB，添加书源仅通过菜单项 menu_add_book_source
      ),
    );
  }

  /// 构建 AppBar（支持多选模式和搜索模式）
  PreferredSizeWidget _buildAppBar(
    BuildContext context,
    BookSourceManageState state,
    BookSourceManageNotifier notifier,
    WidgetRef ref,
  ) {
    if (state.isMultiSelectMode) {
      // 多选模式 AppBar
      return AppBar(
        title: Text(
          AppI18n.tFormat('selected_count_items', [
            state.selectedSources.length,
          ]),
        ),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () {
            notifier.exitMultiSelectMode();
          },
        ),
        actions: [
          // 全选/取消全选（对应原项目 selectAll）
          IconButton(
            icon: Icon(
              state.selectedSources.length == state.sources.length
                  ? Icons.deselect
                  : Icons.select_all,
            ),
            onPressed: () {
              notifier.selectAllSources();
            },
          ),
          // 批量操作菜单（对应原项目 book_source_sel.xml）
          PopupMenuButton<String>(
            iconColor: Theme.of(context).appBarTheme.foregroundColor,
            tooltip: 'more_options'.getString(context),
            onSelected: (value) {
              _handleBatchAction(context, value, notifier, state);
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'enable',
                child: Text('enable'.getString(context)),
              ),
              PopupMenuItem(
                value: 'disable',
                child: Text('disable_label'.getString(context)),
              ),
              PopupMenuItem(
                value: 'top',
                child: Text('to_top'.getString(context)),
              ),
              PopupMenuItem(
                value: 'bottom',
                child: Text('to_bottom'.getString(context)),
              ),
              PopupMenuItem(
                value: 'enableExplore',
                child: Text('enable_explore'.getString(context)),
              ),
              PopupMenuItem(
                value: 'disableExplore',
                child: Text('disable_explore'.getString(context)),
              ),
              PopupMenuItem(
                value: 'group',
                child: Text('add_to_group_action'.getString(context)),
              ),
              PopupMenuItem(
                value: 'removeGroup',
                child: Text('remove_from_group'.getString(context)),
              ),
              PopupMenuItem(
                value: 'checkSource',
                child: Text('check_selected'.getString(context)),
              ),
              PopupMenuItem(
                value: 'exportSelection',
                child: Text('export_selected'.getString(context)),
              ),
              PopupMenuItem(
                value: 'shareSelection',
                child: Text('share_selected'.getString(context)),
              ),
              PopupMenuItem(
                value: 'checkInterval',
                child: Text('range_select'.getString(context)),
              ),
              PopupMenuItem(
                value: 'revert',
                child: Text('revert_selection'.getString(context)),
              ),
              PopupMenuItem(
                value: 'delete',
                child: Text('action_del'.getString(context)),
              ),
            ],
          ),
        ],
      );
    } else if (_showSearchBar) {
      // 搜索模式 AppBar（对应原项目 SearchView）
      return AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            _searchController.clear();
            notifier.setSearchKey('');
            setState(() {
              _showSearchBar = false;
            });
          },
        ),
        title: TextField(
          controller: _searchController,
          autofocus: true,
          decoration: InputDecoration(
            hintText: 'search_book_source_hint'.getString(context),
            border: InputBorder.none,
          ),
          // 实时搜索（对应原项目 onQueryTextChange）
          onChanged: (value) {
            notifier.setSearchKey(value);
          },
          onSubmitted: (value) {
            // 对应原项目 onQueryTextSubmit 返回 false（不做额外操作）
          },
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.clear),
            onPressed: () {
              _searchController.clear();
              notifier.setSearchKey('');
            },
          ),
        ],
      );
    } else {
      // 正常模式 AppBar
      return AppBar(
        title: Text('book_source_manage'.getString(context)),
        actions: [
          // 搜索按钮
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () {
              setState(() {
                _showSearchBar = true;
              });
            },
          ),
          // 排序按钮（对应原项目 ic_sort showAsAction="always"）
          PopupMenuButton<String>(
            icon: const Icon(Icons.sort),
            iconColor: Theme.of(context).appBarTheme.foregroundColor,
            tooltip: 'sort'.getString(context),
            onSelected: (value) {
              _handleSortAction(value, ref);
            },
            itemBuilder: (context) => [
              // 降序开关（对应原项目 menu_sort_desc checkable）
              AccentCheckedPopupMenuItem<String>(
                value: 'sort_desc',
                checked: !state.sortAscending,
                label: 'descending_order'.getString(context),
              ),
              const PopupMenuDivider(),
              // 排序方式（对应原项目 menu_group_sort checkableBehavior="single"）
              ...BookSourceSort.values.map((sortType) {
                String label;
                switch (sortType) {
                  case BookSourceSort.defaultSort:
                    label = 'bookshelf_px_3'.getString(context);
                  case BookSourceSort.weight:
                    label = 'weight_sort'.getString(context);
                  case BookSourceSort.name:
                    label = 'sort_by_name'.getString(context);
                  case BookSourceSort.url:
                    label = 'url_sort'.getString(context);
                  case BookSourceSort.update:
                    label = 'sort_by_lastUpdateTime'.getString(context);
                  case BookSourceSort.respond:
                    label = 'sort_by_respondTime'.getString(context);
                  case BookSourceSort.enable:
                    label = 'enabled_status_sort'.getString(context);
                }
                return AccentCheckedPopupMenuItem<String>(
                  value: 'sort_${sortType.name}',
                  checked: state.sortType == sortType,
                  label: label,
                );
              }),
            ],
          ),
          // 分组按钮（对应原项目 ic_groups showAsAction="always"）
          PopupMenuButton<String>(
            icon: const Icon(Icons.group),
            iconColor: Theme.of(context).appBarTheme.foregroundColor,
            tooltip: 'group'.getString(context),
            onSelected: (value) {
              _handleGroupAction(context, value, ref);
            },
            itemBuilder: (context) => [
              // 分组管理（对应原项目 menu_group_manage）
              PopupMenuItem(
                value: 'group_manage',
                child: Text('group_manage'.getString(context)),
              ),
              const PopupMenuDivider(),
              // 固定分组过滤（对应原项目菜单中的分组子菜单）
              PopupMenuItem(
                value: 'filter_enabled',
                child: Text('enabled'.getString(context)),
              ),
              PopupMenuItem(
                value: 'filter_disabled',
                child: Text('disabled'.getString(context)),
              ),
              PopupMenuItem(
                value: 'filter_need_login',
                child: Text('need_login'.getString(context)),
              ),
              PopupMenuItem(
                value: 'filter_no_group',
                child: Text('no_group_label'.getString(context)),
              ),
              PopupMenuItem(
                value: 'filter_enabled_explore',
                child: Text('enabled_explore'.getString(context)),
              ),
              PopupMenuItem(
                value: 'filter_disabled_explore',
                child: Text('disabled_explore'.getString(context)),
              ),
              // 动态分组列表（对应原项目 source_group）
              if (state.groups.isNotEmpty) const PopupMenuDivider(),
              ...state.groups.map(
                (group) => PopupMenuItem(
                  value: 'filter_group:$group',
                  child: Text(group),
                ),
              ),
            ],
          ),
          // 更多操作菜单（对应原项目 book_source.xml showAsAction="never"）
          PopupMenuButton<String>(
            iconColor: Theme.of(context).appBarTheme.foregroundColor,
            tooltip: 'more_options'.getString(context),
            onSelected: (value) {
              _handleMenuAction(context, value, ref);
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'add_source',
                child: Text('add_book_source'.getString(context)),
              ),
              PopupMenuItem(
                value: 'importLocal',
                child: Text('import_local'.getString(context)),
              ),
              PopupMenuItem(
                value: 'import',
                child: Text('import_on_line'.getString(context)),
              ),
              PopupMenuItem(
                value: 'importQr',
                child: Text('import_by_qr_code'.getString(context)),
              ),
              // 按域名分组（对应原项目 menu_group_sources_by_domain checkable）
              AccentCheckedPopupMenuItem(
                value: 'group_by_domain',
                checked: state.showSourceHost,
                label: 'group_by_domain'.getString(context),
              ),
              PopupMenuItem(
                value: 'help',
                child: Text('help'.getString(context)),
              ),
            ],
          ),
        ],
      );
    }
  }

  /// 构建主体内容
  Widget _buildBody(
    BuildContext context,
    BookSourceManageState state,
    BookSourceManageNotifier notifier,
  ) {
    if (state.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    // 空状态：搜索无结果时保持空白（由搜索框上下文表达），
    // 真正一条书源都没有时才给出提示，否则新用户首次进入会看到完全空白的页面。
    if (state.sources.isEmpty) {
      if (state.searchKey.isNotEmpty) {
        return const SizedBox.shrink();
      }
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.source_outlined,
                size: 64,
                color: Theme.of(context).colorScheme.outline,
              ),
              const SizedBox(height: 16),
              Text(
                'no_book_source_msg'.getString(context),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.outline,
                ),
              ),
            ],
          ),
        ),
      );
    }

    // 使用 DragSelectReorderableListView（方案 A）实现拖拽多选 + 拖拽排序协作
    // 对应原项目 RecyclerView + DragSelectTouchHelper + ItemTouchHelper 三组件协作
    // - DragSelectMode.toggleAndReverse 对齐原项目 Mode.ToggleAndReverse（DragSelectConfig 默认值）
    // - slideSelect=true 对齐原项目 activeSlideSelect()：页面打开即处于 SLIDE 选择模式
    // - reorderEnabled 对齐原项目 itemTouchCallback.isCanDrag：
    //   仅在 sort == Default 且 !groupSourcesByDomain 时为 true
    //
    // 区域分离设计（useExternalDragHandle=true）：
    // - 长按 dragHandle 区域（文字前方矩形，高度撑满 item）→ 触发拖拽排序
    // - 长按其余区域（书名 + 右侧控件）→ 进入多选模式
    // 对齐原项目 ItemTouchHelper + DragSelectTouchHelper 协作
    final isManualSort = state.isDragEnabled && !state.showSourceHost;
    return DragSelectReorderableListView(
      itemCount: state.sources.length,
      slideSelect: true,
      reorderEnabled: isManualSort,
      useExternalDragHandle: true,
      // 对齐 project_memory: slideAreaLeft=16，缩小滑动选择区域
      // 默认 0 会导致整个左半屏都成为 slideArea，过大范围容易误触发卡死路径
      config: const DragSelectConfig(slideAreaLeft: 16),
      callback: _BookSourceDragSelectCallback(
        sources: state.sources,
        onSelectChange: (index, selected) {
          if (index < 0 || index >= state.sources.length) return;
          final source = state.sources[index];
          // 使用"设置语义"而非"切换语义"：DragSelectReorderableListView 的
          // _notifySelectRangeChange 增量算法依赖"设置为指定状态"的契约，
          // toggle 语义会导致已选项被错误取消，触发更多 onSelectChange 调用，
          // 加剧 setState 风暴。对齐 txt_toc_rule_activity.dart 的 selectRule 实现。
          if (selected && !state.isMultiSelectMode) {
            notifier.enterMultiSelectMode(source);
          } else {
            notifier.setSourceSelection(source, selected);
          }
        },
      ),
      selectedIndices: _getSelectedIndices(state),
      onReorder: (oldIndex, newIndex) {
        if (isManualSort) {
          _handleReorder(oldIndex, newIndex, notifier, state);
        }
      },
      keyBuilder: (index) => ValueKey(state.sources[index].bookSourceUrl),
      itemBuilder: (context, index) {
        final source = state.sources[index];

        bool isHeader = false;
        if (state.showSourceHost) {
          if (index == 0) {
            isHeader = true;
          } else {
            final lastHost = _getSourceHost(
              state.sources[index - 1].bookSourceUrl,
            );
            final curHost = _getSourceHost(source.bookSourceUrl);
            isHeader = lastHost != curHost;
          }
        }

        // 使用 RepaintBoundary 隔离每个 item 的绘制层
        // 拖拽时仅重绘被拖拽项，避免整个列表重绘导致卡顿
        return RepaintBoundary(
          child: BookSourceItem(
            key: ValueKey(source.bookSourceUrl),
            source: source,
            isSelected: state.selectedSources.contains(source),
            showSourceHost: state.showSourceHost,
            isHeader: isHeader,
            isDragEnabled: isManualSort,
            // 多选模式下显示 CheckBox（替代 dragHandle），对齐原项目
            // "长按进入多选模式再显示多选框"的设计
            isMultiSelectMode: state.isMultiSelectMode,
            // 传入 item 在 SliverReorderableList 中的索引，
            // 供 dragHandle 区域的 ReorderableDelayedDragStartListener 使用
            index: index,
            onEnabledChanged: (value) {
              notifier.enableSources(value, [source]);
            },
            onSelectionChanged: (selected) {
              // 点击 CheckBox 切换选中状态（对齐原项目 cbBookSource 点击）
              if (selected && !state.isMultiSelectMode) {
                notifier.enterMultiSelectMode(source);
              } else {
                notifier.setSourceSelection(source, selected);
              }
            },
            onTap: () {
              if (state.isMultiSelectMode) {
                // 多选模式下，点击切换选择状态
                notifier.toggleSourceSelection(source);
              } else {
                // 正常模式下，跳转到书源编辑页面
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => BookSourceEditActivity(
                      bookSourceUrl: source.bookSourceUrl,
                    ),
                  ),
                );
              }
            },
            onLongPress: () {
              // 长按其余区域（非 dragHandle）进入多选模式
              // useExternalDragHandle=true 时，dragHandle 区域的
              // ReorderableDelayedDragStartListener 独立处理拖拽，
              // InkWell 只包裹其余区域，两者手势不冲突
              if (!state.isMultiSelectMode) {
                notifier.enterMultiSelectMode(source);
              }
            },
            onEdit: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => BookSourceEditActivity(
                    bookSourceUrl: source.bookSourceUrl,
                  ),
                ),
              );
            },
            onMoreActions: () {
              _showSourceActions(context, source, notifier, state);
            },
          ),
        );
      },
    );
  }

  /// 获取已选中项的索引集合（将 `Set<BookSourcePart>` 转换为 `Set<int>`）
  Set<int> _getSelectedIndices(BookSourceManageState state) {
    final indices = <int>{};
    for (var i = 0; i < state.sources.length; i++) {
      if (state.selectedSources.contains(state.sources[i])) {
        indices.add(i);
      }
    }
    return indices;
  }

  /// 处理拖拽排序（对应原项目 BookSourceAdapter.swap + onClearView）
  void _handleReorder(
    int oldIndex,
    int newIndex,
    BookSourceManageNotifier notifier,
    BookSourceManageState state,
  ) {
    // Flutter SliverReorderableList 约定：当 oldIndex < newIndex 时，newIndex 需减 1
    // 因为 removeAt(oldIndex) 后，后续索引会前移
    final adjustedNewIndex = oldIndex < newIndex ? newIndex - 1 : newIndex;

    // 创建新的排序列表
    final newSources = List<BookSourcePart>.from(state.sources);
    final item = newSources.removeAt(oldIndex);
    newSources.insert(adjustedNewIndex, item);

    // 更新 customOrder（对应原项目 onClearView）
    notifier.upOrder(newSources);
  }

  /// 获取书源主机名
  String _getSourceHost(String url) {
    try {
      final uri = Uri.parse(url);
      return uri.host;
    } catch (e) {
      return url;
    }
  }

  /// 处理排序菜单操作（对应原项目 action_sort 子菜单）
  void _handleSortAction(String action, WidgetRef ref) {
    final notifier = ref.read(bookSourceManageProvider.notifier);

    if (action == 'sort_desc') {
      // 切换降序（对应原项目 menu_sort_desc）
      notifier.toggleSortAscending();
    } else if (action.startsWith('sort_')) {
      final sortName = action.substring(5);
      final sortType = BookSourceSort.values.firstWhere(
        (e) => e.name == sortName,
        orElse: () => BookSourceSort.defaultSort,
      );
      notifier.setSortType(sortType);
    }
  }

  /// 处理分组菜单操作（对应原项目 menu_group 子菜单）
  void _handleGroupAction(BuildContext context, String action, WidgetRef ref) {
    final notifier = ref.read(bookSourceManageProvider.notifier);

    switch (action) {
      case 'group_manage':
        // 分组管理（对应原项目 menu_group_manage）
        _showGroupManageDialog(context, ref);
        break;
      case 'filter_enabled':
        _searchController.text = BookSourceSearchKey.enabled;
        notifier.setSearchKey(BookSourceSearchKey.enabled);
        setState(() {
          _showSearchBar = true;
        });
        break;
      case 'filter_disabled':
        _searchController.text = BookSourceSearchKey.disabled;
        notifier.setSearchKey(BookSourceSearchKey.disabled);
        setState(() {
          _showSearchBar = true;
        });
        break;
      case 'filter_need_login':
        _searchController.text = BookSourceSearchKey.needLogin;
        notifier.setSearchKey(BookSourceSearchKey.needLogin);
        setState(() {
          _showSearchBar = true;
        });
        break;
      case 'filter_no_group':
        _searchController.text = BookSourceSearchKey.noGroup;
        notifier.setSearchKey(BookSourceSearchKey.noGroup);
        setState(() {
          _showSearchBar = true;
        });
        break;
      case 'filter_enabled_explore':
        _searchController.text = BookSourceSearchKey.enabledExplore;
        notifier.setSearchKey(BookSourceSearchKey.enabledExplore);
        setState(() {
          _showSearchBar = true;
        });
        break;
      case 'filter_disabled_explore':
        _searchController.text = BookSourceSearchKey.disabledExplore;
        notifier.setSearchKey(BookSourceSearchKey.disabledExplore);
        setState(() {
          _showSearchBar = true;
        });
        break;
      default:
        // 动态分组过滤（对应原项目 groupId == R.id.source_group）
        if (action.startsWith('filter_group:')) {
          final groupName = action.substring('filter_group:'.length);
          final searchKey = '${BookSourceSearchKey.groupPrefix}$groupName';
          _searchController.text = searchKey;
          notifier.setSearchKey(searchKey);
          setState(() {
            _showSearchBar = true;
          });
        }
        break;
    }
  }

  /// 处理菜单操作（对应原项目 book_source.xml showAsAction="never"）
  Future<void> _handleMenuAction(
    BuildContext context,
    String action,
    WidgetRef ref,
  ) async {
    final notifier = ref.read(bookSourceManageProvider.notifier);

    switch (action) {
      case 'add_source':
        // 添加书源（对应原项目 menu_add_book_source）
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => const BookSourceEditActivity(),
          ),
        );
        break;
      case 'import':
        // 显示导入对话框（从剪贴板或 URL）
        _showImportDialog(context);
        break;
      case 'importLocal':
        // 本地文件导入（对应原项目 importDoc Line 111-115）
        await _importFromLocalFile(context);
        break;
      case 'importQr':
        // 二维码导入（对应原项目 qrResult.launch Line 107-110）
        await _importFromQrCode(context);
        break;
      case 'group_by_domain':
        // 切换按域名分组（对应原项目 menu_group_sources_by_domain Line 257-262）
        notifier.setShowSourceHost(
          !ref.read(bookSourceManageProvider).showSourceHost,
        );
        break;
      case 'help':
        // 帮助（对应原项目 menu_help → showHelp("SourceMBookHelp")）
        _showHelp();
        break;
    }
  }

  /// 本地文件导入（对应原项目 importDoc Line 111-115）
  Future<void> _importFromLocalFile(BuildContext context) async {
    try {
      // 使用 file_selector 选择文件（对应原项目 HandleFileContract）
      final typeGroup = XTypeGroup(
        label: 'book_source_file'.getString(context),
        extensions: ['txt', 'json'],
      );
      final file = await openFile(acceptedTypeGroups: [typeGroup]);
      if (file == null) return;

      if (!context.mounted) return;

      // 显示导入对话框（对应原项目 showDialogFragment(ImportBookSourceDialog(uri.toString()))）
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => ImportBookSourceDialog(source: file.path),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppI18n.tFormat('select_file_failed_arg', [e]))),
      );
    }
  }

  /// 二维码导入（对应原项目 qrResult.launch Line 107-110）
  Future<void> _importFromQrCode(BuildContext context) async {
    try {
      final result = await QrCodeResult.launch(context);
      if (result == null || result.isEmpty) return;

      if (!context.mounted) return;

      // 显示导入对话框（对应原项目 showDialogFragment(ImportBookSourceDialog(it))）
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => ImportBookSourceDialog(source: result),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppI18n.tFormat('scan_qr_failed_arg', [e]))),
      );
    }
  }

  /// 显示书源操作菜单（对应原项目 BookSourceAdapter.showMenu Line 164-206）
  void _showSourceActions(
    BuildContext context,
    BookSourcePart source,
    BookSourceManageNotifier notifier,
    BookSourceManageState state,
  ) {
    // 置顶/置底仅在手动排序时显示（对应原项目 Line 168-170）
    final isDefaultSort = state.sortType == BookSourceSort.defaultSort;

    showModalBottomSheet(
      context: context,
      // 修复：将 builder 参数命名为 sheetContext，避免遮蔽外层 context
      // 外层 context 是 _showSourceActions 的 BuildContext 参数（State 的 context），
      // 在 Navigator.pop(sheetContext) 关闭底部菜单后，仍需使用外层 context
      // 调用 showDialog / Navigator.push / context.mounted 等。
      // 若使用 builder: (context) => 会遮蔽外层 context，pop 后 sheet context
      // 已销毁，导致后续 showDialog / Navigator.push 失败（书源无法删除/登录/搜索/调试）。
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 置顶（对应原项目 menu_top，仅在手动排序时显示）
            if (isDefaultSort)
              ListTile(
                leading: const Icon(Icons.vertical_align_top),
                title: Text('to_top'.getString(context)),
                onTap: () {
                  Navigator.pop(sheetContext);
                  if (state.sortAscending) {
                    notifier.topSource([source]);
                  } else {
                    notifier.bottomSource([source]);
                  }
                },
              ),
            // 置底（对应原项目 menu_bottom，仅在手动排序时显示）
            if (isDefaultSort)
              ListTile(
                leading: const Icon(Icons.vertical_align_bottom),
                title: Text('to_bottom'.getString(context)),
                onTap: () {
                  Navigator.pop(sheetContext);
                  if (state.sortAscending) {
                    notifier.bottomSource([source]);
                  } else {
                    notifier.topSource([source]);
                  }
                },
              ),
            // 登录（对应原项目 menu_login，仅在 hasLoginUrl 时显示）
            if (source.hasLoginUrl)
              ListTile(
                leading: const Icon(Icons.login),
                title: Text('login'.getString(context)),
                onTap: () {
                  Navigator.pop(sheetContext);
                  // 跳转到书源登录页面（对应原项目 SourceLoginActivity）
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => SourceLoginActivity(
                        sourceKey: source.bookSourceUrl,
                        sourceType: 'bookSource',
                      ),
                    ),
                  );
                },
              ),
            // 搜索（对应原项目 menu_search）
            ListTile(
              leading: const Icon(Icons.search),
              title: Text('action_search'.getString(context)),
              onTap: () {
                Navigator.pop(sheetContext);
                // 跳转到搜索页面（对应原项目 SearchActivity + SearchScope）
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => SearchScreen(
                      searchScope: SearchScope.fromBookSourcePart(
                        source,
                      ).toString(),
                    ),
                  ),
                );
              },
            ),
            // 调试
            ListTile(
              leading: const Icon(Icons.bug_report),
              title: Text('debug'.getString(context)),
              onTap: () {
                Navigator.pop(sheetContext);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => BookSourceDebugScreen(
                      bookSourceUrl: source.bookSourceUrl,
                    ),
                  ),
                );
              },
            ),
            // 启用/禁用发现（对应原项目 menu_enable_explore）
            if (source.hasExploreUrl)
              ListTile(
                leading: Icon(
                  source.enabledExplore ? Icons.explore_off : Icons.explore,
                ),
                title: Text(
                  source.enabledExplore
                      ? 'disable_explore'.getString(context)
                      : 'enable_explore'.getString(context),
                ),
                onTap: () {
                  Navigator.pop(sheetContext);
                  notifier.enableExploreSources(!source.enabledExplore, [
                    source,
                  ]);
                },
              ),
            // 删除
            ListTile(
              leading: const Icon(Icons.delete),
              title: Text('action_del'.getString(context)),
              onTap: () async {
                Navigator.pop(sheetContext);
                // 对应原项目 BookSourceActivity.del Line 709-716
                // alert(R.string.draw) { setMessage(R.string.sure_del + "\n" + bookSource.bookSourceName) ... }
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: Text('draw'.getString(context)),
                    content: Text(
                      AppI18n.tFormat('confirm_delete_with_name', [
                        source.bookSourceName,
                      ]),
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

                if (confirmed == true && context.mounted) {
                  await notifier.deleteSources([source]);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('deleted'.getString(context))),
                    );
                  }
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  /// 显示导入书源对话框（对应原项目 showImportDialog Line 587-615）
  Future<void> _showImportDialog(BuildContext context) async {
    final url = await showDialog<String>(
      context: context,
      builder: (dialogContext) => ImportUrlDialog(
        title: AppI18n.t('import_book_source'),
        hintText: AppI18n.t('input_book_source_url_json'),
        cacheKey: 'bookSourceRecordKey',
      ),
    );

    if (url != null && url.isNotEmpty && context.mounted) {
      // 显示导入对话框
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => ImportBookSourceDialog(source: url),
      );
    }
  }

  /// 显示分组管理对话框（对应原项目 GroupManageDialog Line 32-138）
  Future<void> _showGroupManageDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final notifier = ref.read(bookSourceManageProvider.notifier);

    // 获取所有分组（从数据库查询）
    final groups = await appDb.bookSourceDao.allGroups();

    if (!context.mounted) return;

    // 显示分组管理对话框
    await showDialog(
      context: context,
      builder: (context) => GroupManageDialog(
        groups: groups,
        onAddGroup: (groupName) async {
          await notifier.addGroup(groupName);
        },
        onDeleteGroup: (groupName) async {
          await notifier.delGroup(groupName);
        },
        onRenameGroup: (oldName, newName) async {
          await notifier.upGroup(oldName, newName);
        },
      ),
    );
  }

  /// 导出选中书源到文件（对应原项目 menu_export_selection Line 468-483）
  Future<void> _exportSelectionToFile(
    BuildContext context,
    BookSourceManageNotifier notifier,
    BookSourceManageState state,
  ) async {
    if (state.selectedSources.isEmpty) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('please_select_book_source'.getString(context))),
      );
      return;
    }

    try {
      // 保存到临时文件
      final filePath = await notifier.saveSelectedToFile();
      if (filePath == null || !context.mounted) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('export_failed'.getString(context))),
          );
        }
        return;
      }

      // 读取 JSON 内容
      final file = File(filePath);
      final jsonContent = await file.readAsString();

      // 使用 file_selector 保存文件（对应原项目 exportDir.launch）
      final saveLocation = await getSaveLocation(
        suggestedName: 'bookSource.json',
        acceptedTypeGroups: const [
          XTypeGroup(label: 'JSON', extensions: ['json']),
        ],
      );
      if (saveLocation == null) return; // 用户取消

      // 写入文件
      final saveFile = File.fromUri(Uri.file(saveLocation.path));
      await saveFile.writeAsString(jsonContent);

      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppI18n.tFormat('exported_count_sources', [
              state.selectedSources.length,
            ]),
          ),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppI18n.tFormat('export_failed_arg', [e]))),
      );
    }
  }

  /// 分享选中书源（对应原项目 menu_share_source Line 484-491）
  Future<void> _shareSelection(
    BuildContext context,
    BookSourceManageNotifier notifier,
    BookSourceManageState state,
  ) async {
    if (state.selectedSources.isEmpty) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('please_select_book_source'.getString(context))),
      );
      return;
    }

    try {
      // 保存到临时文件
      final filePath = await notifier.saveSelectedToFile();
      if (filePath == null || !context.mounted) return;

      // 使用 share_plus 分享文件（对应原项目 share(it)）
      final result = SharePlus.instance.share(
        ShareParams(
          files: [XFile(filePath)],
          text: 'book_source_share'.getString(context),
        ),
      );

      // share_plus 返回 ShareResult
      await result;
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppI18n.tFormat('share_failed_arg', [e]))),
      );
    }
  }

  /// 显示校验书源对话框（对应原项目 checkSource Line 499-528）
  Future<void> _showCheckSourceDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final currentState = ref.read(bookSourceManageProvider);

    // 1. 获取选中的书源
    final selectedSources = currentState.selectedSources;
    if (selectedSources.isEmpty) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'please_select_book_source_to_check'.getString(context),
          ),
        ),
      );
      return;
    }

    // 2. 显示输入对话框获取校验关键词（对应原项目 Line 500-523）
    final controller = TextEditingController(text: CheckSource.keyword);

    try {
      final keyword = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text('check_book_source'.getString(context)),
          content: TextField(
            controller: controller,
            decoration: InputDecoration(
              hintText: 'input_search_keyword'.getString(context),
              border: const OutlineInputBorder(),
            ),
          ),
          actions: [
            // 校验配置按钮（对应原项目 neutralButton(R.string.check_source_config) Line 521）
            TextButton(
              onPressed: () {
                // 打开校验配置对话框（对应原项目 showDialogFragment<CheckSourceConfig>()）
                Navigator.pop(dialogContext);
                _showCheckSourceConfigDialog();
              },
              child: Text('check_config'.getString(context)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, null),
              child: Text('cancel'.getString(context)),
            ),
            TextButton(
              onPressed: () {
                // 保存关键词配置
                CheckSource.keyword = controller.text;
                CheckSource.putConfig();
                Navigator.pop(dialogContext, controller.text);
              },
              child: Text('start_check'.getString(context)),
            ),
          ],
        ),
      );

      if (keyword == null || !context.mounted) return;

      // 3. 设置回调监听进度（亮屏由 CheckSourceService 自行管理）
      CheckSourceService.onProgress = (message, current, total) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(message),
              duration: const Duration(seconds: 1),
            ),
          );
        }
      };

      CheckSourceService.onComplete = () {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('check_complete'.getString(context))),
          );

          // 自动筛选失效源（对应原项目 Line 637-643）
          _autoFilterInvalidSources(context, ref);
        }
      };

      // 5. 启动校验服务（对应原项目 Line 514）
      checkSourceService.start(selectedSources);

      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppI18n.tFormat('check_start_count_sources', [
              selectedSources.length,
            ]),
          ),
          action: SnackBarAction(
            label: 'stop'.getString(context),
            onPressed: () => checkSourceService.stop(),
          ),
        ),
      );
    } finally {
      controller.dispose();
    }
  }

  /// 显示校验配置对话框（对应原项目 CheckSourceConfig Line 525-527）
  void _showCheckSourceConfigDialog() {
    showDialog(
      context: context,
      builder: (context) => const CheckSourceConfigDialog(),
    );
  }

  /// 自动筛选失效源（对应原项目 observeLiveBus CHECK_SOURCE_DONE Line 637-643）
  void _autoFilterInvalidSources(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(bookSourceManageProvider.notifier);
    final state = ref.read(bookSourceManageProvider);

    // 对应原项目：仅在搜索框为空时才自动筛选失效源
    // if (group.contains("失效") && searchView.query.isEmpty())
    if (_searchController.text.isNotEmpty) return;

    // 检查分组中是否有"失效"关键字
    for (final group in state.groups) {
      if (group.contains('invalid_label'.getString(context))) {
        // 自动搜索"失效"关键字（对应原项目 searchView.setQuery("失效", true)）
        final searchKey = AppI18n.t('invalid_label');
        _searchController.text = searchKey;
        notifier.setSearchKey(searchKey);
        setState(() {
          _showSearchBar = true;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'found_invalid_book_source_filtered'.getString(context),
            ),
          ),
        );
        return;
      }
    }
  }

  /// 处理批量操作（对应原项目 selectActionBar 的批量操作）
  Future<void> _handleBatchAction(
    BuildContext context,
    String action,
    BookSourceManageNotifier notifier,
    BookSourceManageState state,
  ) async {
    final selectedSources = state.selectedSources;

    switch (action) {
      case 'enable':
        if (selectedSources.isEmpty) {
          if (!context.mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('please_select_book_source'.getString(context)),
            ),
          );
          return;
        }
        // 批量启用
        await notifier.enableSources(true, selectedSources);
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppI18n.tFormat('enabled_count_sources', [
                selectedSources.length,
              ]),
            ),
          ),
        );
        break;
      case 'disable':
        if (selectedSources.isEmpty) {
          if (!context.mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('please_select_book_source'.getString(context)),
            ),
          );
          return;
        }
        // 批量禁用
        await notifier.enableSources(false, selectedSources);
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppI18n.tFormat('disabled_count_sources', [
                selectedSources.length,
              ]),
            ),
          ),
        );
        break;
      case 'top':
        if (selectedSources.isEmpty) return;
        // 批量置顶
        await notifier.topSource(selectedSources);
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppI18n.tFormat('topped_count_sources', [selectedSources.length]),
            ),
          ),
        );
        break;
      case 'bottom':
        if (selectedSources.isEmpty) return;
        // 批量置底
        await notifier.bottomSource(selectedSources);
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppI18n.tFormat('bottomed_count_sources', [
                selectedSources.length,
              ]),
            ),
          ),
        );
        break;
      case 'enableExplore':
        if (selectedSources.isEmpty) return;
        // 批量启用发现
        await notifier.enableExploreSources(true, selectedSources);
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppI18n.tFormat('enabled_explore_count_sources', [
                selectedSources.length,
              ]),
            ),
          ),
        );
        break;
      case 'disableExplore':
        if (selectedSources.isEmpty) return;
        // 批量禁用发现
        await notifier.enableExploreSources(false, selectedSources);
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppI18n.tFormat('disabled_explore_count_sources', [
                selectedSources.length,
              ]),
            ),
          ),
        );
        break;
      case 'group':
        // 添加到分组（对应原项目 menu_add_group Line 467）
        await selectionAddToGroups(context, notifier, state);
        break;
      case 'removeGroup':
        // 从分组移除（对应原项目 menu_remove_group Line 468）
        await selectionRemoveFromGroups(context, notifier, state);
        break;
      case 'checkSource':
        // 校验选中（对应原项目 menu_check_source Line 463）
        await _showCheckSourceDialog(context, ref);
        break;
      case 'exportSelection':
        // 导出选中到文件（对应原项目 menu_export_selection Line 468-483）
        await _exportSelectionToFile(context, notifier, state);
        break;
      case 'shareSelection':
        // 分享选中（对应原项目 menu_share_source Line 484-491）
        await _shareSelection(context, notifier, state);
        break;
      case 'checkInterval':
        // 区间选择（对应原项目 menu_check_selected_interval Line 493）
        notifier.checkSelectedInterval();
        break;
      case 'revert':
        // 反选（对应原项目 revertSelection Line 425-427）
        notifier.revertSelection();
        break;
      case 'delete':
        if (selectedSources.isEmpty) return;
        // 批量删除（带确认对话框）
        // 对应原项目 BookSourceActivity.onClickSelectBarMainAction Line 429-433
        // alert(titleResource = R.string.draw, messageResource = R.string.sure_del) { yesButton { ... }; noButton() }
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text('draw'.getString(context)),
            content: Text('del_msg'.getString(context)),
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

        if (confirmed == true && context.mounted) {
          await notifier.deleteSources(selectedSources);
          if (!context.mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppI18n.tFormat('deleted_count_sources', [
                  selectedSources.length,
                ]),
              ),
            ),
          );
          // 退出多选模式
          notifier.exitMultiSelectMode();
        }
        break;
    }
  }

  /// 选中项添加到分组（对应原项目 selectionAddToGroups Line 540-557）
  ///
  /// 显示分组名称输入对话框，将选中书源添加到指定分组
  Future<void> selectionAddToGroups(
    BuildContext context,
    BookSourceManageNotifier notifier,
    BookSourceManageState state,
  ) async {
    final selectedSources = state.selectedSources;
    if (selectedSources.isEmpty) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('please_select_book_source'.getString(context))),
      );
      return;
    }

    final controller = TextEditingController();

    // 显示分组名称输入对话框（对应原项目 selectionAddToGroups）
    try {
      final groupName = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('add_to_group_action'.getString(context)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: controller,
                decoration: InputDecoration(
                  hintText: 'input_group_name_hint'.getString(context),
                  border: const OutlineInputBorder(),
                ),
              ),
              // 显示已有分组供选择（对应原项目 editView.setFilterValues(groups.toList())）
              if (state.groups.isNotEmpty) ...[
                const SizedBox(height: 8),
                const Divider(),
                Text('existing_groups'.getString(context)),
                Wrap(
                  spacing: 8,
                  children: state.groups.map((group) {
                    return ActionChip(
                      label: Text(group),
                      onPressed: () {
                        controller.text = group;
                      },
                    );
                  }).toList(),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, null),
              child: Text('cancel'.getString(context)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, controller.text),
              child: Text('confirm'.getString(context)),
            ),
          ],
        ),
      );

      if (groupName == null || groupName.isEmpty || !context.mounted) return;

      // 执行添加到分组操作
      await notifier.addToGroups(selectedSources, groupName);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppI18n.tFormat('added_to_group_arg', [groupName])),
        ),
      );
    } finally {
      controller.dispose();
    }
  }

  /// 选中项从分组移除（对应原项目 selectionRemoveFromGroups Line 559-577）
  ///
  /// 显示分组名称输入对话框，将选中书源从指定分组移除
  Future<void> selectionRemoveFromGroups(
    BuildContext context,
    BookSourceManageNotifier notifier,
    BookSourceManageState state,
  ) async {
    final selectedSources = state.selectedSources;
    if (selectedSources.isEmpty) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('please_select_book_source'.getString(context))),
      );
      return;
    }

    final controller = TextEditingController();

    // 显示分组名称输入对话框（对应原项目 selectionRemoveFromGroups）
    try {
      final groupName = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('remove_from_group'.getString(context)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: controller,
                decoration: InputDecoration(
                  hintText: 'input_group_name_hint'.getString(context),
                  border: const OutlineInputBorder(),
                ),
              ),
              // 显示已有分组供选择（对应原项目 editView.setFilterValues(groups.toList())）
              if (state.groups.isNotEmpty) ...[
                const SizedBox(height: 8),
                const Divider(),
                Text('existing_groups'.getString(context)),
                Wrap(
                  spacing: 8,
                  children: state.groups.map((group) {
                    return ActionChip(
                      label: Text(group),
                      onPressed: () {
                        controller.text = group;
                      },
                    );
                  }).toList(),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, null),
              child: Text('cancel'.getString(context)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, controller.text),
              child: Text('confirm'.getString(context)),
            ),
          ],
        ),
      );

      if (groupName == null || groupName.isEmpty || !context.mounted) return;

      // 执行从分组移除操作
      await notifier.removeFromGroups(selectedSources, groupName);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppI18n.tFormat('removed_from_group_arg', [groupName])),
        ),
      );
    } finally {
      controller.dispose();
    }
  }

  /// 显示帮助对话框（对应原项目 showHelp("SourceMBookHelp") Line 264）
  Future<void> _showHelp() async {
    try {
      // 从 assets 加载 Markdown 文件（对应原项目 assets.open("web/help/md/SourceMBookHelp.md")）
      final mdText = await rootBundle.loadString(
        'assets/web/help/md/SourceMBookHelp.md',
      );

      if (!mounted) return;

      // 显示文本对话框（对应原项目 showDialogFragment(TextDialog(getString(R.string.help), mdText, TextDialog.Mode.MD))）
      showDialog(
        context: context,
        builder: (context) => TextDialog(
          title: 'help'.getString(context),
          content: mdText,
          mode: TextDialogMode.md,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppI18n.tFormat('load_help_failed', [e]))),
      );
    }
  }
}

/// 书源拖拽选择回调（对齐原项目 BookSourceAdapter.dragSelectCallback）
///
/// 使用 DragSelectMode.toggleAndReverse 模式（DragSelectConfig 默认值），
/// 对应原项目 `Mode.ToggleAndReverse`。选中状态由 BookSourceManageNotifier 维护。
class _BookSourceDragSelectCallback extends DragSelectCallback {
  final List<BookSourcePart> sources;
  final void Function(int index, bool selected) _onSelectChange;

  _BookSourceDragSelectCallback({
    required this.sources,
    required this._onSelectChange,
  });

  @override
  bool isIndexSelectable(int index) => index >= 0 && index < sources.length;

  @override
  void onSelectChange(int index, bool selected) =>
      _onSelectChange(index, selected);
}
