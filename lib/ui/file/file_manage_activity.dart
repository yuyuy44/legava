/// 文件管理页面 - 对应原 Android 项目的 FileManageActivity.kt
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/utils/color_utils.dart';
import 'package:legava/ui/widget/mouse_drag_scroll.dart';
import 'package:open_file/open_file.dart';

// AppStrings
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
  String _searchQuery = '';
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

  /// 返回上一级目录（对应原项目 gotoLastDir）
  ///
  /// 原项目：
  /// ```kotlin
  /// viewModel.subDocs.removeLastOrNull()
  /// pathAdapter.setItems(viewModel.subDocs)
  /// viewModel.upFiles(viewModel.lastDir)   // lastDir = lastOrNull() ?: rootDoc
  /// ```
  void _gotoLastDir() {
    final notifier = ref.read(fileManageViewModelProvider.notifier);
    notifier.removeLastSubDoc();
    unawaited(notifier.upLastDir());
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = ref.watch(fileManageViewModelProvider);
    final theme = Theme.of(context);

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

    // 对应原项目 onBackPressedDispatcher.addCallback: 子目录中按返回键返回上级
    final isInSubDir = viewModel.subDocs.isNotEmpty;
    return PopScope(
      canPop: !isInSubDir,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _gotoLastDir();
      },
      child: Builder(
        builder: (context) {
          // 列表首项 ".." 的路径（子目录里才有，对应上游 lastDir 那一项目）
          final upEntryPath = viewModel.subDocs.isEmpty
              ? null
              : viewModel.subDocs.last.path;
          // 过滤结果只计算一次，避免 O(N²)（对应原项目 updateFiles 后 RecyclerView 增量更新）
          final displayFiles = _getFilteredFiles(viewModel.files, upEntryPath);
          return Scaffold(
            appBar: AppBar(
              // 对应原项目 TitleBar: 嵌入 SearchView（search_view）在标题区域
              title: SizedBox(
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
                    prefixIconConstraints: const BoxConstraints(minWidth: 28),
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
                              color: searchTextColor.withValues(alpha: 0.8),
                            ),
                          )
                        : null,
                    suffixIconConstraints: const BoxConstraints(minWidth: 28),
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
              leading: IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () {
                  if (isInSubDir) {
                    _gotoLastDir();
                  } else {
                    Navigator.pop(context);
                  }
                },
              ),
            ),
            body: Column(
              children: [
                // 路径导航栏
                _buildPathBar(),

                // 文件列表
                Expanded(
                  child: viewModel.isLoading
                      ? const Center(child: CircularProgressIndicator())
                      : ListView.separated(
                          itemCount: displayFiles.length,
                          separatorBuilder: (context, index) =>
                              const VerticalDivider(
                                width: 1,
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

    IconData icon;
    if (isLastDir) {
      icon = FilePickerIcon.getUpDir();
    } else if (isDirectory) {
      icon = FilePickerIcon.getFolder();
    } else {
      icon = FilePickerIcon.getFile();
    }

    return ListTile(
      leading: Icon(icon),
      title: Text(isLastDir ? '..' : fileName),
      onTap: () {
        if (isLastDir) {
          _gotoLastDir();
        } else if (isDirectory) {
          // 对应上游：subDocs.add(item); pathAdapter.setItems(subDocs); upFiles(item)
          final notifier = ref.read(fileManageViewModelProvider.notifier);
          notifier.addSubDoc(file);
          // 子目录首项显示 ".."（对应上游 list = arrayListOf(parentFile) + 子项）
          unawaited(notifier.upFiles(file, withUpEntry: true));
        } else {
          // 打开文件（对应原项目 Line 178-184）
          unawaited(_openFile(file));
        }
      },
      onLongPress: isLastDir
          ? null
          : () {
              _showFileItemMenu(file);
            },
    );
  }

  /// 显示文件项弹出菜单（对应原项目 PopupMenu）
  void _showFileItemMenu(FileSystemEntity file) {
    // 获取长按项的位置用于定位 PopupMenu
    final renderBox = context.findRenderObject() as RenderBox;
    final size = renderBox.size;
    final offset = renderBox.localToGlobal(Offset.zero);
    final position = RelativeRect.fromLTRB(
      offset.dx,
      offset.dy + size.height,
      offset.dx + size.width,
      offset.dy + size.height,
    );

    unawaited(
      showMenu<String>(
        context: context,
        position: position,
        items: [
          PopupMenuItem(
            value: 'delete',
            child: Row(
              children: [
                Icon(Icons.delete, size: 20, color: ColorUtils.popupMenuForeground(Theme.of(context))),
                const SizedBox(width: 8),
                Text('delete'.getString(context)),
              ],
            ),
          ),
        ],
      ).then((value) {
        if (value == 'delete') {
          unawaited(_deleteFile(file));
        }
      }),
    );
  }

  /// 删除文件
  Future<void> _deleteFile(FileSystemEntity file) async {
    await ref.read(fileManageViewModelProvider.notifier).delFile(file);

    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(AppI18n.t('delete_success'))));
    }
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
