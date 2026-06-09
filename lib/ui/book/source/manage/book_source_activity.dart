import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // Clipboard
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_selector/file_selector.dart'; // 文件选择器
import 'package:share_plus/share_plus.dart'; // 分享
import 'package:wakelock_plus/wakelock_plus.dart'; // 保持亮屏
import 'package:shared_preferences/shared_preferences.dart'; // URL历史记录
import 'book_source_view_model.dart';
import 'book_source_sort.dart';
import '../edit/book_source_edit_activity.dart'; // 书源编辑页面
import 'package:legado_flutter/ui/association/import_book_source_dialog.dart'; // 导入书源对话框
import 'package:legado_flutter/data/app_database.dart'; // appDb
import 'group_manage_dialog.dart'; // 分组管理对话框
import 'package:legado_flutter/models/check_source.dart'; // CheckSource
import 'package:legado_flutter/services/check_source_service.dart'; // checkSourceService
import '../debug/book_source_debug_activity.dart'; // 书源调试页面
import 'package:legado_flutter/ui/widget/dialog/text_dialog.dart'; // 文本对话框
import 'book_source_adapter.dart'; // BookSourceItem
import 'package:legado_flutter/ui/login/source_login_activity.dart'; // 书源登录
import 'package:legado_flutter/ui/book/search/search_scope.dart'; // SearchScope
import 'package:legado_flutter/ui/book/search/book_search_activity.dart'; // SearchScreen
import 'package:legado_flutter/data/entities/book_source_part.dart'; // BookSourcePart
import 'package:legado_flutter/ui/qrcode/qrcode_result.dart'; // QrCodeResult
import 'package:legado_flutter/ui/config/check_source_config_dialog.dart'; // CheckSourceConfigDialog
import 'package:legado_flutter/models/debug.dart'; // Debug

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
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// 恢复校验（对应原项目 resumeCheckSource Line 530-537）
  void _resumeCheckSource() {
    if (!Debug.isChecking) return;
    WakelockPlus.enable();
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
        floatingActionButton: state.isMultiSelectMode
            ? null
            : FloatingActionButton(
                onPressed: () {
                  // 跳转到书源编辑页面（添加模式）
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const BookSourceEditActivity(),
                    ),
                  );
                },
                child: const Icon(Icons.add),
              ),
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
            onSelected: (value) {
              _handleBatchAction(context, value, notifier, state);
            },
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'enable', child: Text('启用')),
              const PopupMenuItem(value: 'disable', child: Text('禁用')),
              const PopupMenuItem(value: 'top', child: Text('置顶')),
              const PopupMenuItem(value: 'bottom', child: Text('置底')),
              const PopupMenuItem(
                value: 'enableExplore',
                child: Text('启用发现'),
              ),
              const PopupMenuItem(
                value: 'disableExplore',
                child: Text('禁用发现'),
              ),
              const PopupMenuItem(value: 'group', child: Text('添加到分组')),
              const PopupMenuItem(
                value: 'removeGroup',
                child: Text('从分组移除'),
              ),
              const PopupMenuItem(
                value: 'checkSource',
                child: Text('校验选中'),
              ),
              const PopupMenuItem(
                value: 'exportSelection',
                child: Text('导出选中'),
              ),
              const PopupMenuItem(
                value: 'shareSelection',
                child: Text('分享选中'),
              ),
              const PopupMenuItem(
                value: 'checkInterval',
                child: Text('区间选择'),
              ),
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
            tooltip: '排序',
            onSelected: (value) {
              _handleSortAction(value, ref);
            },
            itemBuilder: (context) => [
              // 降序开关（对应原项目 menu_sort_desc checkable）
              CheckedPopupMenuItem<String>(
                value: 'sort_desc',
                checked: !state.sortAscending,
                child: const Text('降序'),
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
                return CheckedPopupMenuItem<String>(
                  value: 'sort_${sortType.name}',
                  checked: state.sortType == sortType,
                  child: Text(label),
                );
              }),
            ],
          ),
          // 分组按钮（对应原项目 ic_groups showAsAction="always"）
          PopupMenuButton<String>(
            icon: const Icon(Icons.group),
            tooltip: '分组',
            onSelected: (value) {
              _handleGroupAction(context, value, ref);
            },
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
            onSelected: (value) {
              _handleMenuAction(context, value, ref);
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'add_source',
                child: Text('添加书源'),
              ),
              const PopupMenuItem(
                value: 'importLocal',
                child: Text('本地导入'),
              ),
              const PopupMenuItem(
                value: 'import',
                child: Text('网络导入'),
              ),
              const PopupMenuItem(
                value: 'importQr',
                child: Text('二维码导入'),
              ),
              const PopupMenuItem(value: 'export', child: Text('导出书源')),
              const PopupMenuItem(value: 'check', child: Text('校验书源')),
              // 按域名分组（对应原项目 menu_group_sources_by_domain checkable）
              const PopupMenuItem(
                value: 'group_by_domain',
                child: Text('按域名分组'),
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

    if (state.sources.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.library_books, size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            Text('暂无书源', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () {
                // 显示导入对话框
                _showImportDialog(context);
              },
              icon: const Icon(Icons.download),
              label: const Text('导入书源'),
            ),
          ],
        ),
      );
    }

    // 手动排序模式下使用 ReorderableListView（对应原项目 ItemTouchHelper 拖拽排序）
    if (state.isDragEnabled && !state.isMultiSelectMode) {
      return ReorderableListView.builder(
        itemCount: state.sources.length,
        onReorderItem: (oldIndex, newIndex) {
          _handleReorder(oldIndex, newIndex, notifier, state);
        },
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

          return BookSourceItem(
            key: ValueKey(source.bookSourceUrl),
            source: source,
            isSelected: false,
            showSourceHost: state.showSourceHost,
            isHeader: isHeader,
            isDragEnabled: true,
            onEnabledChanged: (value) {
              notifier.enableSources(value, [source]);
            },
            onTap: () {
              // 正常模式下，跳转到书源编辑页面
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => BookSourceEditActivity(
                    bookSourceUrl: source.bookSourceUrl,
                  ),
                ),
              );
            },
            onLongPress: () {
              // 长按进入多选模式（对应原项目 DragSelectTouchHelper）
              notifier.enterMultiSelectMode(source);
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
          );
        },
      );
    }

    // 非手动排序模式或多选模式下使用普通 ListView
    return ListView.builder(
      itemCount: state.sources.length,
      itemBuilder: (context, index) {
        final source = state.sources[index];

        // 实现 isItemHeader 逻辑（对应原项目 Line 300-305）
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

        return BookSourceItem(
          key: ValueKey(source.bookSourceUrl),
          source: source,
          isSelected: state.selectedSources.contains(source),
          showSourceHost: state.showSourceHost,
          isHeader: isHeader,
          isDragEnabled: false,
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
            // 长按进入多选模式（对应原项目 DragSelectTouchHelper）
            if (!state.isMultiSelectMode) {
              notifier.enterMultiSelectMode(source);
            }
          },
          onEdit: () {
            // 跳转到书源编辑页面
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) =>
                    BookSourceEditActivity(bookSourceUrl: source.bookSourceUrl),
              ),
            );
          },
          onMoreActions: () {
            _showSourceActions(context, source, notifier, state);
          },
        );
      },
    );
  }

  /// 处理拖拽排序（对应原项目 BookSourceAdapter.swap + onClearView）
  void _handleReorder(
    int oldIndex,
    int newIndex,
    BookSourceManageNotifier notifier,
    BookSourceManageState state,
  ) {
    // 创建新的排序列表
    final newSources = List<BookSourcePart>.from(state.sources);
    final item = newSources.removeAt(oldIndex);
    newSources.insert(newIndex, item);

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
  void _handleGroupAction(
    BuildContext context,
    String action,
    WidgetRef ref,
  ) {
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
      case 'export':
        // 导出所有书源到剪贴板
        await _exportSources(context, ref);
        break;
      case 'check':
        // 显示校验书源对话框
        await _showCheckSourceDialog(context, ref);
        break;
      case 'group_by_domain':
        // 切换按域名分组（对应原项目 menu_group_sources_by_domain Line 257-262）
        notifier.setShowSourceHost(!ref.read(bookSourceManageProvider).showSourceHost);
        break;
      case 'help':
        // 帮助（对应原项目 menu_help）
        // TODO: 帮助页面需实现具体功能
        break;
    }
  }

  /// 本地文件导入（对应原项目 importDoc Line 111-115）
  Future<void> _importFromLocalFile(BuildContext context) async {
    try {
      // 使用 file_selector 选择文件（对应原项目 HandleFileContract）
      const typeGroup = XTypeGroup(
        label: '书源文件',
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
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 置顶（对应原项目 menu_top，仅在手动排序时显示）
            if (isDefaultSort)
              ListTile(
                leading: const Icon(Icons.vertical_align_top),
                title: const Text('置顶'),
                onTap: () {
                  Navigator.pop(context);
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
                  Navigator.pop(context);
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
                  Navigator.pop(context);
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
                Navigator.pop(context);
                // 跳转到搜索页面（对应原项目 SearchActivity + SearchScope）
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => SearchScreen(
                      searchScope:
                          SearchScope.fromBookSourcePart(source).toString(),
                    ),
                  ),
                );
              },
            ),
            // 编辑
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('编辑'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => BookSourceEditActivity(
                      bookSourceUrl: source.bookSourceUrl,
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
                Navigator.pop(context);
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
                  source.enabledExplore
                      ? Icons.explore_off
                      : Icons.explore,
                ),
                title: Text(
                  source.enabledExplore ? '禁用发现' : '启用发现',
                ),
                onTap: () {
                  Navigator.pop(context);
                  notifier.enableExploreSources(
                    !source.enabledExplore,
                    [source],
                  );
                },
              ),
            // 删除
            ListTile(
              leading: const Icon(Icons.delete),
              title: const Text('删除'),
              onTap: () async {
                Navigator.pop(context);
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('确认删除'),
                    content: Text('确定要删除书源「${source.bookSourceName}」吗？'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('取消'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text(
                          '删除',
                          style: TextStyle(color: Colors.red),
                        ),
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

  /// 导入 URL 历史记录的 SharedPreferences key（对应原项目 importRecordKey）
  static const _importRecordKey = 'bookSourceRecordKey';

  /// 获取导入 URL 历史记录列表（对应原项目 ACache.getAsString(importRecordKey)?.splitNotBlank(",")）
  Future<List<String>> _getImportUrlHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final record = prefs.getString(_importRecordKey);
    if (record == null || record.isEmpty) return [];
    return record.split(',').where((s) => s.trim().isNotEmpty).toList();
  }

  /// 保存导入 URL 到历史记录（对应原项目 cacheUrls.add(0, it); aCache.put(importRecordKey, ...)）
  Future<void> _saveImportUrlHistory(String url) async {
    final urls = await _getImportUrlHistory();
    // 去重后插入到头部
    urls.remove(url);
    urls.insert(0, url);
    // 最多保留20条
    if (urls.length > 20) {
      urls.removeRange(20, urls.length);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_importRecordKey, urls.join(','));
  }

  /// 删除单条导入 URL 历史记录（对应原项目 editView.delCallBack）
  Future<void> _deleteImportUrlHistory(String url) async {
    final urls = await _getImportUrlHistory();
    urls.remove(url);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_importRecordKey, urls.join(','));
  }

  /// 显示导入书源对话框（对应原项目 showImportDialog Line 587-615）
  Future<void> _showImportDialog(BuildContext context) async {
    // 从剪贴板获取内容
    final clipboardData = await Clipboard.getData(Clipboard.kTextPlain);
    if (!context.mounted) return;
    final clipboardText = clipboardData?.text ?? '';

    // 获取 URL 历史记录（对应原项目 aCache.getAsString(importRecordKey)）
    final cacheUrls = await _getImportUrlHistory();

    if (!context.mounted) return;

    // 显示输入对话框
    final controller = TextEditingController(
      // 如果剪贴板内容是 URL，则预填；否则为空
      text: clipboardText.startsWith('http') ? clipboardText : '',
    );

    final url = await showDialog<String>(
      context: context,
      builder: (dialogContext) => _ImportUrlDialog(
        controller: controller,
        cacheUrls: cacheUrls,
        onDeleteHistory: (url) {
          _deleteImportUrlHistory(url);
        },
      ),
    );

    if (url != null && url.isNotEmpty && context.mounted) {
      // 保存到历史记录（对应原项目 if (it.isAbsUrl() && !cacheUrls.contains(it))）
      if (url.startsWith('http')) {
        await _saveImportUrlHistory(url);
      }
      if (!context.mounted) return;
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

  /// 导出书源到剪贴板（对应原项目 saveToFile + share）
  Future<void> _exportSources(BuildContext context, WidgetRef ref) async {
    try {
      // 获取所有书源
      final state = ref.read(bookSourceManageProvider);
      if (state.sources.isEmpty) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('没有可导出的书源')));
        return;
      }

      // 获取完整的书源信息（需要查询数据库）
      final allSources = await appDb.bookSourceDao.all;

      // 导出为 JSON
      final notifier = ref.read(bookSourceManageProvider.notifier);
      final jsonString = await notifier.exportToFile(allSources);

      if (jsonString == null || !context.mounted) return;

      // 复制到剪贴板
      await Clipboard.setData(ClipboardData(text: jsonString));

      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('已导出 ${allSources.length} 个书源到剪贴板'),
          action: SnackBarAction(
            label: '查看',
            onPressed: () {
              // 显示 JSON 预览对话框（使用 TextDialog）
              showDialog(
                context: context,
                builder: (context) => TextDialog(
                  title: 'JSON 预览',
                  content: jsonString,
                  mode: TextDialogMode.text,
                ),
              );
            },
          ),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('导出失败: $e')));
    }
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
    WakelockPlus.enable();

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
      WakelockPlus.disable();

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
            WakelockPlus.disable();
          },
        ),
      ),
    );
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
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('发现有失效书源，已为您自动筛选！')),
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
        await _showBatchGroupDialog(context, notifier, state, isAdd: true);
        break;
      case 'removeGroup':
        // 从分组移除（对应原项目 menu_remove_group Line 468）
        await _showBatchGroupDialog(context, notifier, state, isAdd: false);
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
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('确认删除'),
            content: Text('确定要删除选中的 ${selectedSources.length} 个书源吗？'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('取消'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('删除', style: TextStyle(color: Colors.red)),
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

  /// 显示批量分组对话框（对应原项目 selectionAddToGroups/selectionRemoveFromGroups）
  Future<void> _showBatchGroupDialog(
    BuildContext context,
    BookSourceManageNotifier notifier,
    BookSourceManageState state, {
    required bool isAdd,
  }) async {
    final selectedSources = state.selectedSources;
    if (selectedSources.isEmpty) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('请先选择书源')));
      return;
    }

    final controller = TextEditingController();

    // 显示分组名称输入对话框（对应原项目 selectionAddToGroups/selectionRemoveFromGroups）
    final groupName = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(isAdd ? '添加到分组' : '从分组移除'),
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
            child: const Text('确定'),
          ),
        ],
      ),
    );

    if (groupName == null || groupName.isEmpty || !context.mounted) return;

    // 执行批量分组操作
    if (isAdd) {
      await notifier.addToGroups(selectedSources, groupName);
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('已将选中书源添加到分组 "$groupName"')));
    } else {
      await notifier.removeFromGroups(selectedSources, groupName);
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('已将选中书源从分组 "$groupName" 移除')));
    }
  }
}

/// 导入 URL 对话框 - 支持历史记录和自动补全（对应原项目 showImportDialog）
class _ImportUrlDialog extends StatefulWidget {
  final TextEditingController controller;
  final List<String> cacheUrls;
  final void Function(String url) onDeleteHistory;

  const _ImportUrlDialog({
    required this.controller,
    required this.cacheUrls,
    required this.onDeleteHistory,
  });

  @override
  State<_ImportUrlDialog> createState() => _ImportUrlDialogState();
}

class _ImportUrlDialogState extends State<_ImportUrlDialog> {
  late List<String> _filteredUrls;
  late List<String> _allUrls;

  @override
  void initState() {
    super.initState();
    _allUrls = List.from(widget.cacheUrls);
    _filteredUrls = List.from(widget.cacheUrls);
    widget.controller.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onTextChanged);
    super.dispose();
  }

  void _onTextChanged() {
    final text = widget.controller.text.toLowerCase();
    setState(() {
      if (text.isEmpty) {
        _filteredUrls = List.from(_allUrls);
      } else {
        _filteredUrls =
            _allUrls.where((url) => url.toLowerCase().contains(text)).toList();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('导入书源'),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: widget.controller,
              decoration: const InputDecoration(
                hintText: '输入书源 URL 或 JSON',
                border: OutlineInputBorder(),
              ),
              maxLines: 3,
            ),
            // 历史 URL 列表（对应原项目 editView.setFilterValues(cacheUrls)）
            if (_filteredUrls.isNotEmpty) ...[
              const SizedBox(height: 8),
              const Divider(),
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '历史记录',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ),
              const SizedBox(height: 4),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 200),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: _filteredUrls.length,
                  itemBuilder: (context, index) {
                    final url = _filteredUrls[index];
                    return ListTile(
                      dense: true,
                      title: Text(
                        url,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13),
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.close, size: 16),
                        onPressed: () {
                          // 删除单条历史记录（对应原项目 editView.delCallBack）
                          widget.onDeleteHistory(url);
                          setState(() {
                            _allUrls.remove(url);
                            _filteredUrls.remove(url);
                          });
                        },
                      ),
                      onTap: () {
                        // 选择历史 URL 填入输入框
                        widget.controller.text = url;
                        widget.controller.selection =
                            TextSelection.fromPosition(
                          TextPosition(offset: url.length),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, null),
          child: const Text('取消'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, widget.controller.text),
          child: const Text('导入'),
        ),
      ],
    );
  }
}
