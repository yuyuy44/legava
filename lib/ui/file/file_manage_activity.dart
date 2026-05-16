/// 文件管理页面 - 对应原 Android 项目的 FileManageActivity.kt
library;

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
  final List<FileSystemEntity> _currentFiles = [];
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);

    // 初始化加载文件
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final state = ref.read(fileManageViewModelProvider);
      if (state.rootDoc != null) {
        ref.read(fileManageViewModelProvider.notifier).upFiles(state.rootDoc);
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    setState(() {
      _searchQuery = _searchController.text.toLowerCase();
    });
  }

  /// 获取过滤后的文件列表
  List<FileSystemEntity> get _filteredFiles {
    if (_searchQuery.isEmpty) {
      return _currentFiles;
    }

    return _currentFiles.where((file) {
      final name = _getFileName(file).toLowerCase();
      return name.contains(_searchQuery);
    }).toList();
  }

  String _getFileName(FileSystemEntity entity) {
    return entity.path.split(Platform.pathSeparator).last;
  }

  /// 返回上一级目录
  void _gotoLastDir() {
    if (_subDocs.isNotEmpty) {
      _subDocs.removeLast();
      final lastDir = _subDocs.isNotEmpty ? _subDocs.last : null;
      ref.read(fileManageViewModelProvider.notifier).upFiles(lastDir);
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = ref.watch(fileManageViewModelProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text('file_manage'.getString(context)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if (_subDocs.isNotEmpty) {
              _gotoLastDir();
            } else {
              Navigator.pop(context);
            }
          },
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () {
              showSearch(
                context: context,
                delegate: _FileSearchDelegate(_currentFiles),
              );
            },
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
                : ListView.builder(
                    itemCount: _filteredFiles.length,
                    itemBuilder: (context, index) {
                      final file = _filteredFiles[index];
                      return _buildFileItem(file);
                    },
                  ),
          ),
        ],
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
                ref
                    .read(fileManageViewModelProvider.notifier)
                    .upFiles(state.rootDoc);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8.0),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(FilePickerIcon.getHome(), size: 20),
                    const Text(' root'),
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
              ref.read(fileManageViewModelProvider.notifier).upFiles(dir);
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
          ref.read(fileManageViewModelProvider.notifier).upFiles(file);
        } else {
          // 打开文件（对应原项目 Line 178-184）
          _openFile(file);
        }
      },
      onLongPress: isLastDir
          ? null
          : () {
              _showFileMenu(file);
            },
    );
  }

  /// 显示文件菜单
  void _showFileMenu(FileSystemEntity file) {
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.delete),
              title: Text('delete'.getString(context)),
              onTap: () {
                Navigator.pop(context);
                _deleteFile(file);
              },
            ),
          ],
        ),
      ),
    );
  }

  /// 删除文件
  Future<void> _deleteFile(FileSystemEntity file) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认删除'),
        content: Text('确定要删除 "${_getFileName(file)}" 吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('cancel'.getString(context)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('confirm'.getString(context)),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await ref.read(fileManageViewModelProvider.notifier).delFile(file);

      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('删除成功')));
      }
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
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('无法打开文件: ${result.message}')));
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('打开文件失败: $e')));
    }
  }
}

/// 文件搜索代理
class _FileSearchDelegate extends SearchDelegate<FileSystemEntity?> {
  final List<FileSystemEntity> files;

  _FileSearchDelegate(this.files);

  @override
  List<Widget> buildActions(BuildContext context) {
    return [
      IconButton(
        icon: const Icon(Icons.clear),
        onPressed: () {
          query = '';
        },
      ),
    ];
  }

  @override
  Widget buildLeading(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.arrow_back),
      onPressed: () {
        close(context, null);
      },
    );
  }

  @override
  Widget buildResults(BuildContext context) {
    return _buildSearchList();
  }

  @override
  Widget buildSuggestions(BuildContext context) {
    return _buildSearchList();
  }

  Widget _buildSearchList() {
    final results = files.where((file) {
      final name = file.path.split(Platform.pathSeparator).last.toLowerCase();
      return name.contains(query.toLowerCase());
    }).toList();

    return ListView.builder(
      itemCount: results.length,
      itemBuilder: (context, index) {
        final file = results[index];
        final fileName = file.path.split(Platform.pathSeparator).last;

        return ListTile(
          leading: Icon(
            file is Directory
                ? FilePickerIcon.getFolder()
                : FilePickerIcon.getFile(),
          ),
          title: Text(fileName),
          onTap: () {
            close(context, file);
          },
        );
      },
    );
  }
}
