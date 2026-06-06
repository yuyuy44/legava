/// 发现页面 - 对应原 Android 项目的 ExploreFragment
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/book_source_part.dart';
import 'package:legado_flutter/data/entities/rule/explore_kind.dart';
import 'package:legado_flutter/data/entities/rule/flex_child_style.dart';
import 'package:legado_flutter/helpers/source/book_source_extensions.dart';
import 'package:legado_flutter/ui/book/explore/explore_activity.dart';
import 'package:legado_flutter/ui/book/search/book_search_activity.dart';
import 'package:legado_flutter/ui/book/search/search_scope.dart';
import 'package:legado_flutter/ui/book/source/edit/book_source_edit_activity.dart';
import 'package:legado_flutter/ui/book/source/manage/book_source_activity.dart';
import 'package:legado_flutter/ui/login/source_login_activity.dart';
import 'explore_view_model.dart';

/// 发现页面
class ExplorePage extends ConsumerStatefulWidget {
  const ExplorePage({super.key});

  @override
  ConsumerState<ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends ConsumerState<ExplorePage> {
  final ScrollController _scrollController = ScrollController();
  bool _isSearching = false;
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(exploreViewModelProvider);
    final viewModel = ref.read(exploreViewModelProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: _isSearching
            ? TextField(
                controller: _searchController,
                focusNode: _searchFocusNode,
                decoration: const InputDecoration(
                  hintText: '筛选发现',
                  border: InputBorder.none,
                ),
                textInputAction: TextInputAction.search,
                onChanged: (value) {
                  viewModel.search(value.isEmpty ? null : value);
                },
              )
            : const Text('发现'),
        actions: [
          // 搜索按钮
          IconButton(
            icon: Icon(_isSearching ? Icons.close : Icons.search),
            onPressed: () {
              setState(() {
                _isSearching = !_isSearching;
                if (!_isSearching) {
                  _searchController.clear();
                  viewModel.search(null);
                } else {
                  _searchFocusNode.requestFocus();
                }
              });
            },
          ),
          // 分组菜单按钮（对应原项目 menu_group）
          PopupMenuButton<String>(
            icon: const Icon(Icons.group),
            tooltip: '分组',
            onSelected: (group) {
              _searchController.text = 'group:$group';
              viewModel.search('group:$group');
              if (!_isSearching) {
                setState(() {
                  _isSearching = true;
                });
              }
            },
            itemBuilder: (context) {
              return state.groups
                  .map((group) => PopupMenuItem(
                        value: group,
                        child: Text(group),
                      ))
                  .toList();
            },
          ),
          // 书源管理按钮（对应原项目 BookSourceActivity）
          IconButton(
            icon: const Icon(Icons.manage_search),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const BookSourceManageScreen(),
                ),
              );
            },
          ),
        ],
      ),
      body: state.sources.isEmpty
          ? Center(
              child: state.isLoading
                  ? const CircularProgressIndicator()
                  // 对应原项目: tvEmptyMsg.isGone = it.isNotEmpty() || searchView.query.isNotEmpty()
                  // 仅在无搜索关键字且列表为空时显示空提示
                  : (state.searchKey == null || state.searchKey!.isEmpty)
                      ? const Text('暂无发现书源')
                      : const SizedBox.shrink(),
            )
          : ListView.builder(
              controller: _scrollController,
              itemCount: state.sources.length,
              itemBuilder: (context, index) {
                final source = state.sources[index];
                final isExpanded = state.expandedIndex == index;
                return _ExploreSourceItem(
                  source: source,
                  isExpanded: isExpanded,
                  onToggle: () => viewModel.toggleExpand(index),
                  onExploreKindTap: (kind) =>
                      _openExplore(source, kind),
                  onLongPress: () => _showItemMenu(source, index, viewModel),
                );
              },
            ),
    );
  }

  /// 打开发现分类详情
  ///
  /// 对应原项目 ExploreFragment.openExplore()
  void _openExplore(BookSourcePart source, ExploreKind kind) {
    if (kind.url == null || kind.url!.isEmpty) return;
    if (kind.title.startsWith('ERROR:')) {
      // 显示错误详情
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('ERROR'),
          content: Text(kind.url ?? ''),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('确定'),
            ),
          ],
        ),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ExploreActivity(
          sourceUrl: source.bookSourceUrl,
          exploreUrl: kind.url!,
          exploreName: kind.title,
        ),
      ),
    );
  }

  /// 显示书源项长按菜单
  ///
  /// 对应原项目 ExploreAdapter.showMenu()
  void _showItemMenu(
    BookSourcePart source,
    int index,
    ExploreViewModel viewModel,
  ) {
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 书源名称标题
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                source.bookSourceName,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const Divider(height: 1),
            // 编辑书源（对应原项目 menu_edit）
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('编辑书源'),
              onTap: () {
                Navigator.of(context).pop();
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => BookSourceEditActivity(
                      bookSourceUrl: source.bookSourceUrl,
                    ),
                  ),
                );
              },
            ),
            // 置顶（对应原项目 menu_top）
            ListTile(
              leading: const Icon(Icons.vertical_align_top),
              title: const Text('置顶'),
              onTap: () {
                Navigator.of(context).pop();
                viewModel.topSource(source);
              },
            ),
            // 登录书源（对应原项目 menu_login）- 仅当有登录URL时显示
            if (source.hasLoginUrl)
              ListTile(
                leading: const Icon(Icons.login),
                title: const Text('登录书源'),
                onTap: () {
                  Navigator.of(context).pop();
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => SourceLoginActivity(
                        sourceType: 'bookSource',
                        sourceKey: source.bookSourceUrl,
                      ),
                    ),
                  );
                },
              ),
            // 搜索书源（对应原项目 menu_search）
            ListTile(
              leading: const Icon(Icons.search),
              title: const Text('搜索书源'),
              onTap: () {
                Navigator.of(context).pop();
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => SearchScreen(
                      searchScope:
                          SearchScope.fromBookSourcePart(source).toString(),
                    ),
                  ),
                );
              },
            ),
            // 刷新探索分类（对应原项目 menu_refresh）
            ListTile(
              leading: const Icon(Icons.refresh),
              title: const Text('刷新探索分类'),
              onTap: () async {
                Navigator.of(context).pop();
                try {
                  final bookSource =
                      await appDb.bookSourceDao.getBookSource(
                    source.bookSourceUrl,
                  );
                  if (bookSource != null) {
                    await bookSource.clearExploreKindsCache();
                  }
                } catch (e) {
                  // 忽略
                }
                // 先折叠再展开以刷新分类
                viewModel.compressExplore();
                viewModel.toggleExpand(index);
              },
            ),
            // 删除（对应原项目 menu_del）
            ListTile(
              leading: const Icon(Icons.delete, color: Colors.red),
              title: const Text('删除', style: TextStyle(color: Colors.red)),
              onTap: () {
                Navigator.of(context).pop();
                _showDeleteConfirmDialog(source, viewModel);
              },
            ),
          ],
        ),
      ),
    );
  }

  /// 显示删除确认对话框
  void _showDeleteConfirmDialog(
    BookSourcePart source,
    ExploreViewModel viewModel,
  ) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除书源'),
        content: Text('确定要删除书源 "${source.bookSourceName}" 吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              viewModel.deleteSource(source);
            },
            child: const Text('删除', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}

/// 书源项 Widget（支持展开/折叠探索分类）
///
/// 对应原项目 ExploreAdapter 中的 ItemFindBookBinding 布局
class _ExploreSourceItem extends StatefulWidget {
  final BookSourcePart source;
  final bool isExpanded;
  final VoidCallback onToggle;
  final void Function(ExploreKind kind) onExploreKindTap;
  final VoidCallback onLongPress;

  const _ExploreSourceItem({
    required this.source,
    required this.isExpanded,
    required this.onToggle,
    required this.onExploreKindTap,
    required this.onLongPress,
  });

  @override
  State<_ExploreSourceItem> createState() => _ExploreSourceItemState();
}

class _ExploreSourceItemState extends State<_ExploreSourceItem> {
  bool _isLoadingKinds = false;
  List<ExploreKind>? _exploreKinds;

  @override
  void initState() {
    super.initState();
    if (widget.isExpanded) {
      _loadExploreKinds();
    }
  }

  @override
  void didUpdateWidget(_ExploreSourceItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isExpanded && !oldWidget.isExpanded) {
      _loadExploreKinds();
    } else if (!widget.isExpanded && oldWidget.isExpanded) {
      setState(() {
        _exploreKinds = null;
        _isLoadingKinds = false;
      });
    }
  }

  /// 加载探索分类
  ///
  /// 对应原项目 ExploreAdapter.convert() 中 exIndex == position 的逻辑
  Future<void> _loadExploreKinds() async {
    setState(() {
      _isLoadingKinds = true;
    });

    try {
      final bookSource = await appDb.bookSourceDao.getBookSource(
        widget.source.bookSourceUrl,
      );

      if (bookSource == null) {
        if (!mounted) return;
        setState(() {
          _isLoadingKinds = false;
          _exploreKinds = [];
        });
        return;
      }

      final kinds = await bookSource.exploreKinds();

      if (!mounted) return;
      setState(() {
        _isLoadingKinds = false;
        _exploreKinds = kinds;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoadingKinds = false;
        _exploreKinds = [ExploreKind(title: 'ERROR: $e', url: e.toString())];
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: widget.onToggle,
      onLongPress: widget.onLongPress,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 书源标题行（对应原项目 llTitle）
            Row(
              children: [
                // 展开/折叠箭头图标
                Icon(
                  widget.isExpanded
                      ? Icons.keyboard_arrow_down
                      : Icons.keyboard_arrow_right,
                  size: 24,
                  color: widget.source.enabled ? null : Colors.grey,
                ),
                const SizedBox(width: 8),
                // 书源名称
                Expanded(
                  child: Text(
                    widget.source.bookSourceName,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: widget.source.enabled ? null : Colors.grey,
                    ),
                  ),
                ),
                // 启用状态指示器
                Icon(
                  widget.source.enabled ? Icons.check_circle : Icons.cancel,
                  color: widget.source.enabled ? Colors.green : Colors.red,
                  size: 18,
                ),
              ],
            ),
            // 分组信息
            if (widget.source.bookSourceGroup != null &&
                widget.source.bookSourceGroup!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(left: 32, top: 2),
                child: Text(
                  widget.source.bookSourceGroup!,
                  style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                ),
              ),
            // 探索分类标签区域（对应原项目 flexbox）
            if (widget.isExpanded) ...[
              const SizedBox(height: 8),
              if (_isLoadingKinds)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                )
              else if (_exploreKinds != null && _exploreKinds!.isNotEmpty)
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: _exploreKinds!.map((kind) {
                    // 对应原项目 kind.style().apply(tv)
                    final kindStyle = kind.getStyle();
                    return _buildKindChip(kind, kindStyle);
                  }).toList(),
                )
              else if (_exploreKinds != null && _exploreKinds!.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text('暂无分类', style: TextStyle(color: Colors.grey)),
                ),
            ],
          ],
        ),
      ),
    );
  }

  /// 构建分类标签（对应原项目 ExploreAdapter.upKindList 中 kind.style().apply(tv)）
  Widget _buildKindChip(ExploreKind kind, FlexChildStyle kindStyle) {
    // 对应原项目 FlexChildStyle.apply() 中的布局参数
    // layoutWrapBefore: 强制在此子项前换行
    // layoutFlexBasisPercent: 基于百分比的宽度（-1 表示不设置）
    final chip = ActionChip(
      label: Text(kind.title),
      onPressed: kind.url != null && kind.url!.isNotEmpty
          ? () => widget.onExploreKindTap(kind)
          : null,
    );

    // 应用 FlexChildStyle（对应原项目 kind.style().apply(tv)）
    // Flutter 的 Wrap 不支持 FlexboxLayout 的全部属性，
    // 但可以通过 SizedBox 控制宽度和换行行为
    if (kindStyle.layoutFlexBasisPercent > 0) {
      // layoutFlexBasisPercent: 基于父容器宽度的百分比
      return SizedBox(
        width: kindStyle.layoutFlexBasisPercent *
            MediaQuery.of(context).size.width,
        child: chip,
      );
    }

    if (kindStyle.layoutWrapBefore) {
      // layoutWrapBefore: 在此子项前强制换行
      return Wrap(
        children: [
          const SizedBox(width: double.infinity, height: 0),
          chip,
        ],
      );
    }

    return chip;
  }
}
