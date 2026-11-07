/// 文件管理页面 - 对应原 Android 项目的 FileManageActivity.kt
///
/// 对齐上游的部分：目录导航（root / 面包屑 / ".."）、搜索过滤、
/// 文件夹在前按名称排序、点击打开文件或进入目录、".." 不响应长按。
///
/// **有意增强（上游 FileAdapter 只有「长按 → 弹出单个删除菜单」）**：
/// - 长按进入多选并高亮，点击切换选中，支持全选 / 取消全选 / 计数
/// - 批量删除带二次确认（上游单文件删除没有确认），逐项失败不影响其余项
/// - 新建文件夹、列表项显示大小与修改时间、空目录与加载失败提示
///
/// 多选相关的文案与交互词汇沿用替换规则页（select_all / selected_count_total
/// / delete_selected / unselect_all_short_format），不新增语言资源。
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/ui/widget/mouse_drag_scroll.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/utils/convert_extensions.dart';
import 'package:open_file/open_file.dart';

import 'file_manage_view_model.dart';
import 'utils/file_picker_icon.dart';

/// 文件管理页面
class FileManageActivity extends ConsumerStatefulWidget {
  const FileManageActivity({super.key});

  @override
  ConsumerState<FileManageActivity> createState() => _FileManageActivityState();
}

class _FileManageActivityState extends ConsumerState<FileManageActivity> {
  // 目录导航历史由 FileManageViewModel.subDocs 持有（对应原项目
  // FileManageViewModel.subDocs），不再在页面里另存一份，避免两处状态不同步。
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  // 新建文件夹的输入框复用同一个 controller：showDialog 返回时 route
  // 还没走完退出动画，此时 dispose 会让仍挂在树上的 TextField 抛
  // "used after being disposed"。放在 State.dispose 里统一释放。
  final TextEditingController _folderNameController = TextEditingController();
  String _searchQuery = '';

  /// 多选状态：用路径而不是 FileSystemEntity 做 key —— 列表刷新后实体对象
  /// 会重建，但路径不变，选中态不会丢。
  final Set<String> _selectedPaths = {};
  bool _isSelectionMode = false;

  /// 文件 stat 缓存：ListView 滚动会反复 build item，缓存后每个文件
  /// 在同一次目录列表里只 stat 一次。
  final Map<String, Future<FileStat>> _statFutures = {};

  // 过滤结果缓存（对应原项目 RecyclerView + DiffUtil 增量更新，
  // 避免 build() 中 itemCount + itemBuilder 多次访问 getter 导致 O(N²) 过滤）
  List<FileSystemEntity>? _filterCacheRef;
  List<FileSystemEntity>? _filterCacheValue;
  String _filterCacheKey = '\x00';

  @override
  void initState() {
    super.initState();

    // 初始化加载文件
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final state = ref.read(fileManageViewModelProvider);
      if (state.rootDoc != null) {
        unawaited(
          ref.read(fileManageViewModelProvider.notifier).upFiles(state.rootDoc),
        );
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    _folderNameController.dispose();
    super.dispose();
  }

  /// 获取过滤后的文件列表（对应原项目 updateFiles 方法）
  /// 搜索时保留 ".." 父目录项（对应原项目 it.name == dirParent || it.name.contains(searchView.query)）
  ///
  /// 使用 identical() 引用比较 + key 缓存，避免 build() 中 itemCount 和 itemBuilder
  /// 多次访问导致 O(N²) 过滤。数据源 [files] 来自 viewModel.files（Riverpod state
  /// 未变时返回同一引用，缓存命中率高）。
  ///
  /// [upEntryPath] 列表首项 ".." 对应的目录路径（非子目录时为 null）。
  List<FileSystemEntity> _getFilteredFiles(
    List<FileSystemEntity> files,
    String? upEntryPath,
  ) {
    final cacheKey = '$_searchQuery\x00$upEntryPath';
    if (identical(_filterCacheRef, files) &&
        _filterCacheKey == cacheKey &&
        _filterCacheValue != null) {
      return _filterCacheValue!;
    }
    if (!identical(_filterCacheRef, files)) {
      // 目录内容换了（进入子目录 / 删除 / 新建），旧的 stat 结果作废
      _statFutures.clear();
    }
    _filterCacheRef = files;
    _filterCacheKey = cacheKey;
    if (_searchQuery.isEmpty) {
      _filterCacheValue = files;
    } else {
      _filterCacheValue = files.where((file) {
        // 对应原项目: it.name == dirParent || it.name.contains(searchView.query)
        if (upEntryPath != null && upEntryPath == file.path) return true;
        final name = _getFileName(file).toLowerCase();
        return name.contains(_searchQuery);
      }).toList();
    }
    return _filterCacheValue!;
  }

  String _getFileName(FileSystemEntity entity) {
    return entity.path.split(Platform.pathSeparator).last;
  }

  /// 可参与选择的文件项（".." 永不参与，对齐上游长按判断）
  List<FileSystemEntity> _selectableFiles(
    List<FileSystemEntity> displayFiles,
    String? upEntryPath,
  ) {
    if (upEntryPath == null) return displayFiles;
    return displayFiles.where((f) => f.path != upEntryPath).toList();
  }

  void _enterSelectionMode(FileSystemEntity file) {
    setState(() {
      _isSelectionMode = true;
      _selectedPaths.add(file.path);
    });
  }

  void _toggleSelection(String path) {
    setState(() {
      if (!_selectedPaths.remove(path)) {
        _selectedPaths.add(path);
      }
    });
  }

  void _toggleSelectAll(
    List<FileSystemEntity> selectable,
    bool allSelected,
  ) {
    setState(() {
      _selectedPaths.clear();
      if (!allSelected) {
        _selectedPaths.addAll(selectable.map((f) => f.path));
      }
    });
  }

  void _exitSelectionMode() {
    if (!_isSelectionMode && _selectedPaths.isEmpty) return;
    setState(() {
      _isSelectionMode = false;
      _selectedPaths.clear();
    });
  }

  /// 导航到别的目录前清掉选择，避免把上一目录的路径带过去
  void _clearSelectionOnNavigate() {
    if (!_isSelectionMode && _selectedPaths.isEmpty) return;
    setState(() {
      _isSelectionMode = false;
      _selectedPaths.clear();
    });
  }

  /// 返回上一级目录（对应原项目 gotoLastDir）
  ///
  /// 原项目：
  /// ```kotlin
  /// viewModel.subDocs.removeLastOrNull()
  /// pathAdapter.setItems(viewModel.subDocs)
  /// viewModel.upFiles(viewModel.lastDir)   // lastDir = lastOrNull() ?: rootDoc
  /// ```
  void _gotoLastDir() {
    _clearSelectionOnNavigate();
    final notifier = ref.read(fileManageViewModelProvider.notifier);
    notifier.removeLastSubDoc();
    unawaited(notifier.upLastDir());
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = ref.watch(fileManageViewModelProvider);
    final theme = Theme.of(context);

    // 目录加载失败时给一次提示（upFiles 的 catch）。显示在帧后，
    // 避免在 build 期间调用 ScaffoldMessenger。
    ref.listen<String?>(
      fileManageViewModelProvider.select((s) => s.error),
      (previous, next) {
        if (next == null || next.isEmpty) return;
        WidgetsBinding.instance.addPostFrameCallback((_) => _showSnack(next));
      },
    );

    // 对应原项目 view_search.xml: 圆角半透明背景搜索栏
    final searchBgColor = theme.brightness == Brightness.dark
        ? Colors.white.withValues(alpha: 0.1)
        : Colors.black.withValues(alpha: 0.05);
    // 搜索框在 AppBar 里，背景是 primaryColor，文字必须按 **primaryColor**
    // 亮度取色（appBarTheme.foregroundColor）。
    // 若沿用 textTheme.bodyLarge —— 那是按「页面背景」取色的，浅色主题下是
    // 深色文字，压在深色的 AppBar 上完全看不清。
    final searchTextColor =
        theme.appBarTheme.foregroundColor ?? theme.colorScheme.onPrimary;

    // 对应原项目 onBackPressedDispatcher.addCallback: 子目录中按返回键返回上级。
    // 多选模式优先级更高：先退出选择，再处理目录返回。
    final isInSubDir = viewModel.subDocs.isNotEmpty;
    return PopScope(
      canPop: !isInSubDir && !_isSelectionMode,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (_isSelectionMode) {
          _exitSelectionMode();
        } else {
          _gotoLastDir();
        }
      },
      child: Builder(
        builder: (context) {
          // 列表首项 ".." 的路径（子目录里才有，对应上游 lastDir 那一项目）
          final upEntryPath = viewModel.subDocs.isEmpty
              ? null
              : viewModel.subDocs.last.path;
          // 过滤结果只计算一次，避免 O(N²)（对应原项目 updateFiles 后 RecyclerView 增量更新）
          final displayFiles = _getFilteredFiles(viewModel.files, upEntryPath);
          final selectable = _selectableFiles(displayFiles, upEntryPath);
          final allSelected = selectable.isNotEmpty &&
              selectable.every((f) => _selectedPaths.contains(f.path));

          return Scaffold(
            appBar: AppBar(
              leading: _isSelectionMode
                  ? IconButton(
                      icon: const Icon(Icons.close),
                      tooltip: AppI18n.t('cancel'),
                      onPressed: _exitSelectionMode,
                    )
                  : IconButton(
                      icon: const Icon(Icons.arrow_back),
                      onPressed: () {
                        if (isInSubDir) {
                          _gotoLastDir();
                        } else {
                          Navigator.pop(context);
                        }
                      },
                    ),
              title: _isSelectionMode
                  ? Text(
                      AppI18n.tFormat('selected_count_total', [
                        _selectedPaths.length,
                        selectable.length,
                      ]),
                    )
                  : SizedBox(
                      height: 30,
                      // 对应原项目 bg_searchview: 圆角35dp半透明背景
                      child: TextField(
                        controller: _searchController,
                        focusNode: _searchFocusNode,
                        decoration: InputDecoration(
                          // 对应原项目 queryHint = "屏幕查找 • 文件管理"
                          hintText:
                              '${'screen'.getString(context)} • ${'file_manage'.getString(context)}',
                          hintStyle: TextStyle(
                            fontSize: 14,
                            color: searchTextColor.withValues(alpha: 0.7),
                          ),
                          // 对应原项目 searchHintIcon = ic_search_hint
                          prefixIcon: Icon(
                            Icons.search,
                            size: 16,
                            color: searchTextColor.withValues(alpha: 0.8),
                          ),
                          prefixIconConstraints:
                              const BoxConstraints(minWidth: 28),
                          suffixIcon: _searchController.text.isNotEmpty
                              ? GestureDetector(
                                  onTap: () {
                                    _searchController.clear();
                                    setState(() {
                                      _searchQuery = '';
                                    });
                                  },
                                  child: Icon(
                                    Icons.clear,
                                    size: 16,
                                    color: searchTextColor.withValues(
                                      alpha: 0.8,
                                    ),
                                  ),
                                )
                              : null,
                          suffixIconConstraints:
                              const BoxConstraints(minWidth: 28),
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(),
                          filled: true,
                          fillColor: searchBgColor,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(35),
                            borderSide: BorderSide.none,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(35),
                            borderSide: BorderSide.none,
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(35),
                            borderSide: BorderSide.none,
                          ),
                        ),
                        style: TextStyle(fontSize: 14, color: searchTextColor),
                        // 对应原项目 onQueryTextChange: 实时过滤
                        onChanged: (value) {
                          setState(() {
                            _searchQuery = value.toLowerCase();
                          });
                        },
                      ),
                    ),
              actions: _isSelectionMode
                  ? <Widget>[
                      IconButton(
                        icon: Icon(
                          allSelected ? Icons.deselect : Icons.select_all,
                        ),
                        tooltip: allSelected
                            ? AppI18n.tFormat('unselect_all_short_format', [
                                _selectedPaths.length,
                                selectable.length,
                              ])
                            : AppI18n.t('select_all'),
                        onPressed: selectable.isEmpty
                            ? null
                            : () => _toggleSelectAll(selectable, allSelected),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline),
                        tooltip: AppI18n.t('delete_selected'),
                        onPressed: _selectedPaths.isEmpty
                            ? null
                            : _deleteSelection,
                      ),
                    ]
                  : <Widget>[
                      IconButton(
                        icon: const Icon(Icons.create_new_folder_outlined),
                        tooltip: AppI18n.t('create_folder'),
                        onPressed: _showCreateFolderDialog,
                      ),
                    ],
            ),
            body: Column(
              children: [
                // 路径导航栏
                _buildPathBar(),

                // 文件列表
                Expanded(
                  child: viewModel.isLoading
                      ? const Center(child: CircularProgressIndicator())
                      : displayFiles.isEmpty
                          ? Center(child: Text(AppI18n.t('no_file_data')))
                          : ListView.separated(
                              itemCount: displayFiles.length,
                              // 上游的 VerticalDivider 是「垂直列表的水平分隔线」
                              // ItemDecoration；Flutter 的 VerticalDivider 画的
                              // 是竖线，放在 separator 里既看不见又占宽度。
                              separatorBuilder: (context, index) =>
                                  const Divider(
                                height: 1,
                                indent: 16,
                                endIndent: 16,
                              ),
                              itemBuilder: (context, index) {
                                final file = displayFiles[index];
                                return _buildFileItem(file, upEntryPath);
                              },
                            ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  /// 构建路径导航栏（对应原项目 PathAdapter + headerView "root"）
  Widget _buildPathBar() {
    final subDocs = ref.watch(fileManageViewModelProvider).subDocs;
    return SizedBox(
      height: 40,
      child: MouseDragScroll(
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          itemCount: subDocs.length + 1,
          itemBuilder: (context, index) {
            if (index == 0) {
              return InkWell(
                onTap: () {
                  // 对应原项目 headerView: subDocs.clear(); upFiles(rootDoc)
                  _clearSelectionOnNavigate();
                  final notifier = ref.read(
                    fileManageViewModelProvider.notifier,
                  );
                  notifier.clearSubDocs();
                  unawaited(
                    notifier.upFiles(
                      ref.read(fileManageViewModelProvider).rootDoc,
                    ),
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8.0),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(FilePickerIcon.getHome(), size: 20),
                      Text(' ${AppI18n.t('root_dir')}'),
                      const Icon(Icons.chevron_right, size: 16),
                    ],
                  ),
                ),
              );
            }

            final dir = subDocs[index - 1];
            final isLast = index == subDocs.length;

            return InkWell(
              onTap: () {
                // 对应原项目 PathAdapter 点击：
                //   subDocs = subDocs.subList(0, layoutPosition); upFiles(subDocs.lastOrNull())
                _clearSelectionOnNavigate();
                final notifier = ref.read(fileManageViewModelProvider.notifier);
                notifier.setSubDocs(subDocs.take(index).toList());
                unawaited(notifier.upFiles(dir, withUpEntry: true));
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8.0),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_getFileName(dir)),
                    if (!isLast) const Icon(Icons.chevron_right, size: 16),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  /// 构建文件项
  ///
  /// [lastDirPath] 当前目录路径（列表里渲染为 ".." 的那一项，
  /// 对应上游 `item == viewModel.lastDir`）。
  Widget _buildFileItem(FileSystemEntity file, String? lastDirPath) {
    final isLastDir = lastDirPath != null && lastDirPath == file.path;
    final isDirectory = file is Directory;
    final fileName = _getFileName(file);
    final isSelected = _selectedPaths.contains(file.path);
    final accent = Theme.of(context).colorScheme.primary;

    IconData icon;
    if (isLastDir) {
      icon = FilePickerIcon.getUpDir();
    } else if (isDirectory) {
      icon = FilePickerIcon.getFolder();
    } else {
      icon = FilePickerIcon.getFile();
    }

    return ListTile(
      key: ValueKey('file_${file.path}'),
      // 选中高亮：背景色 + 前置勾选图标，两者都给，避免浅色主题下看不出来
      selected: isSelected,
      selectedTileColor: accent.withValues(alpha: 0.12),
      leading: _isSelectionMode && !isLastDir
          ? Icon(
              isSelected ? Icons.check_circle : Icons.radio_button_unchecked,
              color: isSelected ? accent : null,
            )
          : Icon(icon),
      title: Text(isLastDir ? '..' : fileName),
      subtitle: isLastDir ? null : _buildFileSubtitle(file),
      onTap: () => _onItemTap(file, isLastDir),
      // 长按进入多选并选中（上游是弹单文件删除菜单，本端改为标准选择交互）
      onLongPress: isLastDir
          ? null
          : () => _isSelectionMode
              ? _toggleSelection(file.path)
              : _enterSelectionMode(file),
    );
  }

  void _onItemTap(FileSystemEntity file, bool isLastDir) {
    if (isLastDir) {
      // ".." 不参与选择；在多选模式下点它仍然返回上级并退出选择
      _clearSelectionOnNavigate();
      _gotoLastDir();
      return;
    }
    if (_isSelectionMode) {
      _toggleSelection(file.path);
      return;
    }
    if (file is Directory) {
      // 对应上游：subDocs.add(item); pathAdapter.setItems(subDocs); upFiles(item)
      _clearSelectionOnNavigate();
      final notifier = ref.read(fileManageViewModelProvider.notifier);
      notifier.addSubDoc(file);
      // 子目录首项显示 ".."（对应上游 list = arrayListOf(parentFile) + 子项）
      unawaited(notifier.upFiles(file, withUpEntry: true));
    } else {
      // 打开文件（对应原项目 Line 178-184）
      unawaited(_openFile(file));
    }
  }

  /// 文件项副标题：文件大小 + 修改时间（目录只显示时间）
  Widget _buildFileSubtitle(FileSystemEntity file) {
    final style = Theme.of(context).textTheme.bodySmall;
    return FutureBuilder<FileStat>(
      future: _statOf(file),
      builder: (context, snapshot) {
        final stat = snapshot.data;
        // 未拿到 stat 时用空格占位，保持行高稳定，不出现跳动
        final text = stat == null
            ? ' '
            : file is Directory
                ? _formatDateTime(stat.modified)
                : '${ConvertUtils.formatFileSize(stat.size)}  ·  '
                    '${_formatDateTime(stat.modified)}';
        return Text(
          text,
          style: style,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        );
      },
    );
  }

  Future<FileStat> _statOf(FileSystemEntity file) =>
      _statFutures.putIfAbsent(file.path, () => file.stat());

  String _formatDateTime(DateTime t) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${t.year}-${two(t.month)}-${two(t.day)} '
        '${two(t.hour)}:${two(t.minute)}';
  }

  /// 批量删除（带二次确认）
  ///
  /// 上游单文件删除直接执行、没有确认，删除目录还是 recursive 的，
  /// 风险较高；这里对单项和多项统一走确认对话框。
  Future<void> _deleteSelection() async {
    if (_selectedPaths.isEmpty) return;
    final count = _selectedPaths.length;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppI18n.t('draw')),
        content: Text(
          '${AppI18n.t('del_msg')}\n'
          '${AppI18n.tFormat('selected_count_items', ['$count'])}',
        ),
        actions: [
          TextButton(
            key: const ValueKey('delete_confirm_cancel'),
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(AppI18n.t('no')),
          ),
          TextButton(
            key: const ValueKey('delete_confirm_yes'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(AppI18n.t('yes')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final all = ref.read(fileManageViewModelProvider).files;
    final targets =
        all.where((f) => _selectedPaths.contains(f.path)).toList();
    final error =
        await ref.read(fileManageViewModelProvider.notifier).delFiles(targets);
    if (!mounted) return;

    _exitSelectionMode();
    _showSnack(
      error == null
          ? AppI18n.t('delete_success')
          : AppI18n.tFormat('delete_failed', [error]),
    );
  }

  /// 新建文件夹
  Future<void> _showCreateFolderDialog() async {
    _folderNameController.clear();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppI18n.t('create_folder')),
        content: TextField(
          key: const ValueKey('create_folder_name_field'),
          controller: _folderNameController,
          autofocus: true,
          decoration: InputDecoration(
            hintText: AppI18n.t('folder_name_hint'),
          ),
          onSubmitted: (value) => Navigator.of(ctx).pop(value.trim()),
        ),
        actions: [
          TextButton(
            key: const ValueKey('create_folder_cancel'),
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(AppI18n.t('cancel')),
          ),
          TextButton(
            key: const ValueKey('create_folder_confirm'),
            onPressed: () =>
                Navigator.of(ctx).pop(_folderNameController.text.trim()),
            child: Text(AppI18n.t('create')),
          ),
        ],
      ),
    );
    if (name == null || !mounted) return;

    final error =
        await ref.read(fileManageViewModelProvider.notifier).createFolder(name);
    if (!mounted) return;
    _showSnack(error ?? AppI18n.t('create_success'));
  }

  /// 打开文件（对应原项目 Line 178-184）
  Future<void> _openFile(FileSystemEntity file) async {
    if (file is! File) return;

    try {
      // 使用 open_file 包打开文件（对应原项目 openFileUri）
      final result = await OpenFile.open(file.path);

      if (!mounted) return;

      // 检查打开结果
      if (result.type != ResultType.done) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppI18n.tFormat('cannot_open_file_msg_format', [result.message]),
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppI18n.tFormat('open_file_failed_format', [e])),
        ),
      );
    }
  }
}
