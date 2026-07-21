import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_selector/file_selector.dart'; // 文件选择器
import 'package:share_plus/share_plus.dart'; // 分享
import 'package:wakelock_plus/wakelock_plus.dart'; // 保持亮屏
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
import 'package:legava_flutter/models/debug.dart'; // Debug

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
    _searchController.dispose();
    super.dispose();
  }

  /// 恢复校验（对应原项目 resumeCheckSource Line 530-537）
  void _resumeCheckSource() {
    if (!Debug.isChecking) return;
    _keepScreenOn(true);
    checkSourceService.resume();
  }

  /// 保持屏幕常亮（对应原项目 keepScreenOn Line 676-685）
  ///
  /// 校验时保持屏幕常亮，使用 wakelock_plus 插件
  /// [on] - true 启用常亮，false 关闭常亮
  void _keepScreenOn(bool on) {
    if (on) {
      WakelockPlus.enable();
    } else {
      WakelockPlus.disable();
    }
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
        title: Text('已选择 ${state.selectedSources.length} 项'),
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
            tooltip: '更多选项',
            onSelected: (value) {
              _handleBatchAction(context, value, notifier, state);
            },
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'enable', child: Text('启用')),
              const PopupMenuItem(value: 'disable', child: Text('禁用')),
              const PopupMenuItem(value: 'top', child: Text('置顶')),
              const PopupMenuItem(value: 'bottom', child: Text('置底')),
              const PopupMenuItem(value: 'enableExplore', child: Text('启用发现')),
              const PopupMenuItem(value: 'disableExplore', child: Text('禁用发现')),
              const PopupMenuItem(value: 'group', child: Text('添加到分组')),
              const PopupMenuItem(value: 'removeGroup', child: Text('从分组移除')),
              const PopupMenuItem(value: 'checkSource', child: Text('校验选中')),
              const PopupMenuItem(
                value: 'exportSelection',
                child: Text('导出选中'),
              ),
              const PopupMenuItem(value: 'shareSelection', child: Text('分享选中')),
              const PopupMenuItem(value: 'checkInterval', child: Text('区间选择')),
              const PopupMenuItem(value: 'revert', child: Text('反选')),
              const PopupMenuItem(value: 'delete', child: Text('删除')),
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
          decoration: const InputDecoration(
            hintText: '搜索书源（支持"已启用"、"需要登录"、"group:分组名"等）',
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
        title: const Text('书源管理'),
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
            tooltip: '排序',
            onSelected: (value) {
              _handleSortAction(value, ref);
            },
            itemBuilder: (context) => [
              // 降序开关（对应原项目 menu_sort_desc checkable）
              AccentCheckedPopupMenuItem<String>(
                value: 'sort_desc',
                checked: !state.sortAscending,
                label: '降序',
              ),
              const PopupMenuDivider(),
              // 排序方式（对应原项目 menu_group_sort checkableBehavior="single"）
              ...BookSourceSort.values.map((sortType) {
                String label;
                switch (sortType) {
                  case BookSourceSort.defaultSort:
                    label = '手动排序';
                  case BookSourceSort.weight:
                    label = '权重排序';
                  case BookSourceSort.name:
                    label = '名称排序';
                  case BookSourceSort.url:
                    label = 'URL排序';
                  case BookSourceSort.update:
                    label = '更新时间排序';
                  case BookSourceSort.respond:
                    label = '响应时间排序';
                  case BookSourceSort.enable:
                    label = '启用状态排序';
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
            tooltip: '分组',
            onSelected: (value) {
              _handleGroupAction(context, value, ref);
            },
            itemBuilder: (context) => [
              // 分组管理（对应原项目 menu_group_manage）
              const PopupMenuItem(value: 'group_manage', child: Text('分组管理')),
              const PopupMenuDivider(),
              // 固定分组过滤（对应原项目菜单中的分组子菜单）
              const PopupMenuItem(value: 'filter_enabled', child: Text('已启用')),
              const PopupMenuItem(value: 'filter_disabled', child: Text('已禁用')),
              const PopupMenuItem(
                value: 'filter_need_login',
                child: Text('需要登录'),
              ),
              const PopupMenuItem(value: 'filter_no_group', child: Text('无分组')),
              const PopupMenuItem(
                value: 'filter_enabled_explore',
                child: Text('已启用发现'),
              ),
              const PopupMenuItem(
                value: 'filter_disabled_explore',
                child: Text('已禁用发现'),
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
            tooltip: '更多选项',
            onSelected: (value) {
              _handleMenuAction(context, value, ref);
            },
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'add_source', child: Text('新建书源')),
              const PopupMenuItem(value: 'importLocal', child: Text('本地导入')),
              const PopupMenuItem(value: 'import', child: Text('网络导入')),
              const PopupMenuItem(value: 'importQr', child: Text('二维码导入')),
              // 按域名分组（对应原项目 menu_group_sources_by_domain checkable）
              AccentCheckedPopupMenuItem(
                value: 'group_by_domain',
                checked: state.showSourceHost,
                label: '按域名分组',
              ),
              const PopupMenuItem(value: 'help', child: Text('帮助')),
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

    // 对齐原项目：无空状态 UI，空列表直接显示空容器
    if (state.sources.isEmpty) {
      return const SizedBox.shrink();
    }

    // 使用 DragSelectReorderableListView（方案 A）实现拖拽多选 + 拖拽排序协作
    // 对应原项目 RecyclerView + DragSelectTouchHelper + ItemTouchHelper 三组件协作
    // - DragSelectMode.toggleAndReverse 对齐原项目 Mode.ToggleAndReverse（DragSelectConfig 默认值）
    // - slideSelect=true 对齐原项目 activeSlideSelect()：页面打开即处于 SLIDE 选择模式
    // - reorderEnabled 对齐原项目 itemTouchCallback.isCanDrag：
    //   仅在 sort == Default 且 !groupSourcesByDomain 时为 true
    final isManualSort =
        state.isDragEnabled && !state.showSourceHost;
    return DragSelectReorderableListView(
      itemCount: state.sources.length,
      slideSelect: true,
      reorderEnabled: isManualSort,
      // 启用外部拖拽手柄模式：item 自行在 dragHandle 区域嵌入
      // ReorderableDelayedDragStartListener，实现长按 item 主体进入多选模式、
      // 长按 dragHandle 触发排序的区域分离设计。
      // 对齐原项目 ItemTouchHelper + DragSelectTouchHelper 协作：
      //   - 原项目 ItemTouchHelper 通过 isLongPressDragEnabled() 控制是否启用长按拖拽
      //   - 选择通过 checkbox（Flutter 改用长按 item 主体替代，因无 checkbox UI）
      //   - 排序通过长按 dragHandle（Flutter 改用 listener 局部包裹）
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
            // 传入 item 在 SliverReorderableList 中的索引，
            // 供 dragHandle 区域的 ReorderableDelayedDragStartListener 使用
            index: index,
            onEnabledChanged: (value) {
              notifier.enableSources(value, [source]);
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
              // 长按 item 主体进入多选模式（对应原项目 checkbox 选择）
              // useExternalDragHandle=true 时，长按 item 主体不会被排序拦截器消费，
              // 可直接触发 onLongPress。长按 dragHandle 区域才会触发排序。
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
      const typeGroup = XTypeGroup(label: '书源文件', extensions: ['txt', 'json']);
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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('选择文件失败: $e')));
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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('扫码失败: $e')));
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
                title: const Text('置顶'),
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
                title: const Text('置底'),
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
                title: const Text('登录'),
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
              title: const Text('搜索'),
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
              title: const Text('调试'),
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
                title: Text(source.enabledExplore ? '禁用发现' : '启用发现'),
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
              title: const Text('删除'),
              onTap: () async {
                Navigator.pop(sheetContext);
                // 对应原项目 BookSourceActivity.del Line 709-716
                // alert(R.string.draw) { setMessage(R.string.sure_del + "\n" + bookSource.bookSourceName) ... }
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('提醒'),
                    content: Text(
                      '是否确认删除？\n${source.bookSourceName}',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('否'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('是'),
                      ),
                    ],
                  ),
                );

                if (confirmed == true && context.mounted) {
                  await notifier.deleteSources([source]);
                  if (context.mounted) {
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(const SnackBar(content: Text('已删除')));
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
      builder: (dialogContext) => const ImportUrlDialog(
        title: '导入书源',
        hintText: '输入书源 URL 或 JSON',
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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('请先选择书源')));
      return;
    }

    try {
      // 保存到临时文件
      final filePath = await notifier.saveSelectedToFile();
      if (filePath == null || !context.mounted) {
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('导出失败')));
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
        SnackBar(content: Text('已导出 ${state.selectedSources.length} 个书源到文件')),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('导出失败: $e')));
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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('请先选择书源')));
      return;
    }

    try {
      // 保存到临时文件
      final filePath = await notifier.saveSelectedToFile();
      if (filePath == null || !context.mounted) return;

      // 使用 share_plus 分享文件（对应原项目 share(it)）
      final result = SharePlus.instance.share(
        ShareParams(files: [XFile(filePath)], text: '书源分享'),
      );

      // share_plus 返回 ShareResult
      await result;
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('分享失败: $e')));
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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('请先选择要校验的书源')));
      return;
    }

    // 2. 显示输入对话框获取校验关键词（对应原项目 Line 500-523）
    final controller = TextEditingController(text: CheckSource.keyword);

    try {
      final keyword = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('校验书源'),
          content: TextField(
            controller: controller,
            decoration: const InputDecoration(
              hintText: '输入搜索关键词',
              border: OutlineInputBorder(),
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
              child: const Text('校验配置'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, null),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () {
                // 保存关键词配置
                CheckSource.keyword = controller.text;
                CheckSource.putConfig();
                Navigator.pop(dialogContext, controller.text);
              },
              child: const Text('开始校验'),
            ),
          ],
        ),
      );

      if (keyword == null || !context.mounted) return;

      // 3. 保持亮屏（对应原项目 keepScreenOn(true) Line 507）
      _keepScreenOn(true);

      // 4. 设置回调监听进度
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
        // 关闭亮屏（对应原项目 keepScreenOn(false) Line 629）
        _keepScreenOn(false);

        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('校验完成')));

          // 自动筛选失效源（对应原项目 Line 637-643）
          _autoFilterInvalidSources(context, ref);
        }
      };

      // 5. 启动校验服务（对应原项目 Line 514）
      checkSourceService.start(selectedSources);

      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('开始校验 ${selectedSources.length} 个书源'),
          action: SnackBarAction(
            label: '停止',
            onPressed: () {
              checkSourceService.stop();
              _keepScreenOn(false);
            },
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
      if (group.contains('失效')) {
        // 自动搜索"失效"关键字（对应原项目 searchView.setQuery("失效", true)）
        final searchKey = '失效';
        _searchController.text = searchKey;
        notifier.setSearchKey(searchKey);
        setState(() {
          _showSearchBar = true;
        });
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('发现有失效书源，已为您自动筛选！')));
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
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('请先选择书源')));
          return;
        }
        // 批量启用
        await notifier.enableSources(true, selectedSources);
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('已启用 ${selectedSources.length} 个书源')),
        );
        break;
      case 'disable':
        if (selectedSources.isEmpty) {
          if (!context.mounted) return;
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('请先选择书源')));
          return;
        }
        // 批量禁用
        await notifier.enableSources(false, selectedSources);
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('已禁用 ${selectedSources.length} 个书源')),
        );
        break;
      case 'top':
        if (selectedSources.isEmpty) return;
        // 批量置顶
        await notifier.topSource(selectedSources);
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('已置顶 ${selectedSources.length} 个书源')),
        );
        break;
      case 'bottom':
        if (selectedSources.isEmpty) return;
        // 批量置底
        await notifier.bottomSource(selectedSources);
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('已置底 ${selectedSources.length} 个书源')),
        );
        break;
      case 'enableExplore':
        if (selectedSources.isEmpty) return;
        // 批量启用发现
        await notifier.enableExploreSources(true, selectedSources);
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('已启用 ${selectedSources.length} 个书源发现')),
        );
        break;
      case 'disableExplore':
        if (selectedSources.isEmpty) return;
        // 批量禁用发现
        await notifier.enableExploreSources(false, selectedSources);
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('已禁用 ${selectedSources.length} 个书源发现')),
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
            title: const Text('提醒'),
            content: const Text('是否确认删除？'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('否'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('是'),
              ),
            ],
          ),
        );

        if (confirmed == true && context.mounted) {
          await notifier.deleteSources(selectedSources);
          if (!context.mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('已删除 ${selectedSources.length} 个书源')),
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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('请先选择书源')));
      return;
    }

    final controller = TextEditingController();

    // 显示分组名称输入对话框（对应原项目 selectionAddToGroups）
    try {
      final groupName = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('添加到分组'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: controller,
                decoration: const InputDecoration(
                  hintText: '输入分组名称（多个分组用逗号分隔）',
                  border: OutlineInputBorder(),
                ),
              ),
              // 显示已有分组供选择（对应原项目 editView.setFilterValues(groups.toList())）
              if (state.groups.isNotEmpty) ...[
                const SizedBox(height: 8),
                const Divider(),
                const Text('已有分组：'),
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
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, controller.text),
              child: const Text('确认'),
            ),
          ],
        ),
      );

      if (groupName == null || groupName.isEmpty || !context.mounted) return;

      // 执行添加到分组操作
      await notifier.addToGroups(selectedSources, groupName);
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('已将选中书源添加到分组 "$groupName"')));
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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('请先选择书源')));
      return;
    }

    final controller = TextEditingController();

    // 显示分组名称输入对话框（对应原项目 selectionRemoveFromGroups）
    try {
      final groupName = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('从分组移除'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: controller,
                decoration: const InputDecoration(
                  hintText: '输入分组名称（多个分组用逗号分隔）',
                  border: OutlineInputBorder(),
                ),
              ),
              // 显示已有分组供选择（对应原项目 editView.setFilterValues(groups.toList())）
              if (state.groups.isNotEmpty) ...[
                const SizedBox(height: 8),
                const Divider(),
                const Text('已有分组：'),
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
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, controller.text),
              child: const Text('确认'),
            ),
          ],
        ),
      );

      if (groupName == null || groupName.isEmpty || !context.mounted) return;

      // 执行从分组移除操作
      await notifier.removeFromGroups(selectedSources, groupName);
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('已将选中书源从分组 "$groupName" 移除')));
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
        builder: (context) =>
            TextDialog(title: '帮助', content: mdText, mode: TextDialogMode.md),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('加载帮助文件失败: $e')));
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
