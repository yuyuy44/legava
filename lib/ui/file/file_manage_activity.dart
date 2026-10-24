/// 文件管理页面 - 对应原 Android 项目的 FileManageActivity.kt
library;

import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/utils/app_i18n.dart';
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
  final List<Directory> _subDocs = [];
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
  List<FileSystemEntity> _getFilteredFiles(List<FileSystemEntity> files) {
    if (identical(_filterCacheRef, files) &&
        _filterCacheKey == _searchQuery &&
        _filterCacheValue != null) {
      return _filterCacheValue!;
    }
    _filterCacheRef = files;
    _filterCacheKey = _searchQuery;
    if (_searchQuery.isEmpty) {
      _filterCacheValue = files;
    } else {
      _filterCacheValue = files.where((file) {
        final isLastDir =
            _subDocs.isNotEmpty && _subDocs.last.path == file.path;
        // 对应原项目: it.name == dirParent || it.name.contains(searchView.query)
        if (isLastDir) return true;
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
  void _gotoLastDir() {
    if (_subDocs.isEmpty) return;
    _subDocs.removeLast();
    // 对应原项目 viewModel.lastDir = subDocs.lastOrNull() ?: rootDoc：
    // 回到根目录时要加载 rootDoc，不能传 null（否则列表为空）。
    final state = ref.read(fileManageViewModelProvider);
    final target = _subDocs.isNotEmpty ? _subDocs.last : state.rootDoc;
    unawaited(
      ref.read(fileManageViewModelProvider.notifier).upFiles(
        target,
        // 根目录不显示 ".."（对应上游 parentFile == rootDoc 分支）
        withUpEntry: _subDocs.isNotEmpty,
      ),
    );
  }

  /// 是否在子目录中（对应原项目 viewModel.lastDir != viewModel.rootDoc）
  bool get _isInSubDir => _subDocs.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final viewModel = ref.watch(fileManageViewModelProvider);
    final theme = Theme.of(context);

    // 对应原项目 view_search.xml: 圆角半透明背景搜索栏
    final searchBgColor = theme.brightness == Brightness.dark
        ? Colors.white.withValues(alpha: 0.1)
        : Colors.black.withValues(alpha: 0.05);

    // 对应原项目 onBackPressedDispatcher.addCallback: 子目录中按返回键返回上级
    return PopScope(
      canPop: !_isInSubDir,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _gotoLastDir();
      },
      child: Builder(
        builder: (context) {
          // 过滤结果只计算一次，避免 O(N²)（对应原项目 updateFiles 后 RecyclerView 增量更新）
          final displayFiles = _getFilteredFiles(viewModel.files);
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
                    hintStyle: const TextStyle(fontSize: 14),
                    // 对应原项目 searchHintIcon = ic_search_hint
                    prefixIcon: const Icon(Icons.search, size: 16),
                    prefixIconConstraints: const BoxConstraints(minWidth: 28),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? GestureDetector(
                            onTap: () {
                              _searchController.clear();
                              setState(() {
                                _searchQuery = '';
                              });
                            },
                            child: const Icon(Icons.clear, size: 16),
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
                  style: const TextStyle(fontSize: 14),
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
                  if (_isInSubDir) {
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
                            return _buildFileItem(file);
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

  /// 构建路径导航栏
  Widget _buildPathBar() {
    return SizedBox(
      height: 40,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: _subDocs.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return InkWell(
              onTap: () {
                _subDocs.clear();
                final state = ref.read(fileManageViewModelProvider);
                unawaited(
                  ref
                      .read(fileManageViewModelProvider.notifier)
                      .upFiles(state.rootDoc),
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

          final dir = _subDocs[index - 1];
          final isLast = index == _subDocs.length;

          return InkWell(
            onTap: () {
              _subDocs.removeRange(index, _subDocs.length);
              unawaited(
                ref
                    .read(fileManageViewModelProvider.notifier)
                    .upFiles(dir, withUpEntry: true),
              );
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
    );
  }

  /// 构建文件项
  Widget _buildFileItem(FileSystemEntity file) {
    final isLastDir = _subDocs.isNotEmpty && _subDocs.last.path == file.path;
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
          _subDocs.add(file);
          // 子目录首项显示 ".."（对应上游 list = arrayListOf(parentFile) + 子项）
          unawaited(
            ref
                .read(fileManageViewModelProvider.notifier)
                .upFiles(file, withUpEntry: true),
          );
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
                const Icon(Icons.delete, size: 20),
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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(AppI18n.t('delete_success'))));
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
