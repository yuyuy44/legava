import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/constants/app_pattern.dart'; // archiveFileRegex
import 'package:legado_flutter/data/app_database.dart'; // appDb
import 'package:legado_flutter/helpers/config/app_config.dart'; // AppConfig
import 'package:legado_flutter/helpers/config/local_config.dart'; // LocalConfig
import 'package:legado_flutter/models/local_book/local_book.dart'; // LocalBookUtils
import 'package:legado_flutter/models/remote/remote_book.dart';
import 'package:legado_flutter/ui/about/app_log_dialog.dart'; // AppLogDialog
import 'package:legado_flutter/ui/widget/dialog/text_dialog.dart'; // TextDialog
import 'package:legado_flutter/utils/archive_utils.dart'; // ArchiveUtils
import 'package:path/path.dart' as path;

import '../../read/read_book_activity.dart';
import '../base_import_book_activity.dart';
import 'remote_book_adapter.dart';
import 'remote_book_sort.dart';
import 'remote_view_model.dart';
import 'servers_dialog.dart';

/// 远程书籍页面 - 对应原 Android 项目的 RemoteBookActivity
class RemoteBookActivity extends BaseImportBookActivity {
  const RemoteBookActivity({super.key});

  @override
  ConsumerState<RemoteBookActivity> createState() => _RemoteBookActivityState();
}

class _RemoteBookActivityState extends ConsumerState<RemoteBookActivity> {
  final List<RemoteBook> _dirList = [];
  bool _isLoading = false;

  /// 搜索模式标志（对应原项目 SearchView 嵌入标题栏）
  bool _isSearching = false;

  /// 搜索文本控制器
  final TextEditingController _searchController = TextEditingController();

  /// 搜索焦点节点
  final FocusNode _searchFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    // 初始化 WebDAV
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initData();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  /// 初始化数据
  Future<void> _initData() async {
    try {
      await ref.read(remoteBookProvider.notifier).initData();
      _upPath();
      // 对应原项目 initView 中 showHelp("webDavBookHelp")
      if (!LocalConfig.webDavBookHelpVersionIsLast) {
        _showHelp('webDavBookHelp');
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('初始化失败: $e')));
    }
  }

  /// 更新路径显示（对应原项目 upPath Line 171-182）
  void _upPath() {
    setState(() {
      _isLoading = true;
    });

    // 构建路径（用于显示）
    _buildPath();

    // 加载远程书籍列表
    ref
        .read(remoteBookProvider.notifier)
        .loadRemoteBookList(_dirList.isNotEmpty ? _dirList.last.path : null)
        .then((_) {
          if (mounted) {
            setState(() {
              _isLoading = false;
            });
          }
        });
  }

  /// 构建路径字符串（对应原项目 Line 173-180）
  String _buildPath() {
    final viewModel = ref.read(remoteBookProvider.notifier);

    // 根据是否是默认 WebDAV 决定根路径
    String path;
    if (viewModel.isDefaultWebdav) {
      path = 'books/';
    } else {
      path = '/';
    }

    // 拼接目录列表
    for (final dir in _dirList) {
      path = '$path${dir.filename}/';
    }

    return path;
  }

  /// 返回上一级目录
  bool _goBackDir() {
    if (_dirList.isEmpty) {
      return false;
    }
    _dirList.removeLast();
    _upPath();
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(remoteBookProvider);

    return Scaffold(
      appBar: AppBar(
        // 对应原项目 searchView 嵌入标题栏
        title: _isSearching
            ? TextField(
                controller: _searchController,
                focusNode: _searchFocusNode,
                decoration: const InputDecoration(
                  hintText: '筛选 • 远程书籍',
                  border: InputBorder.none,
                ),
                style: Theme.of(context).textTheme.bodyLarge,
                onChanged: _onSearchTextChanged,
              )
            : const Text('远程书籍'),
        actions: [
          // 搜索按钮（对应原项目 SearchView）
          IconButton(
            icon: Icon(_isSearching ? Icons.close : Icons.search),
            tooltip: '搜索',
            onPressed: _toggleSearch,
          ),
          // 刷新按钮（对应原项目 menu_refresh）
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: '刷新',
            onPressed: _isLoading ? null : _upPath,
          ),
          // 排序菜单（对应原项目 menu_sort）
          PopupMenuButton<String>(
            onSelected: (value) => _handleMenuSelected(value),
            itemBuilder: (context) => [
              // 排序子菜单（对应原项目 menu_sort 的 submenu）
              const PopupMenuItem<String>(
                value: 'sort_name',
                child: Text('按名称排序'),
              ),
              const PopupMenuItem<String>(
                value: 'sort_time',
                child: Text('按时间排序'),
              ),
              const PopupMenuDivider(),
              // 服务器配置（对应原项目 menu_server_config）
              const PopupMenuItem<String>(
                value: 'server_config',
                child: Text('服务器配置'),
              ),
              // 帮助（对应原项目 menu_help）
              const PopupMenuItem<String>(
                value: 'help',
                child: Text('帮助'),
              ),
              // 日志（对应原项目 menu_log）
              const PopupMenuItem<String>(
                value: 'log',
                child: Text('日志'),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // 路径导航栏
          _buildPathBar(),

          // 书籍列表
          Expanded(
            child: state.books.isEmpty
                ? Center(
                    child: Text(
                      '暂无书籍',
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: Theme.of(context).disabledColor,
                      ),
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: () async => _upPath(),
                    child: ListView.builder(
                      itemCount: state.books.length,
                      itemBuilder: (context, index) {
                        final book = state.books[index];
                        final isSelected =
                            state.selectedBooks.contains(book);

                        return RemoteBookAdapter(
                          remoteBook: book,
                          isSelected: isSelected,
                          onTap: () => _handleBookTap(book),
                          onLongPress: book.isOnBookShelf
                              ? () => _confirmAddToBookshelfAgain(book)
                              : null,
                        );
                      },
                    ),
                  ),
          ),

          // 选择操作栏
          if (state.selectedBooks.isNotEmpty) _buildSelectActionBar(state),
        ],
      ),
    );
  }

  /// 切换搜索模式（对应原项目 SearchView 展开/收起）
  void _toggleSearch() {
    setState(() {
      _isSearching = !_isSearching;
      if (!_isSearching) {
        _searchController.clear();
        // 退出搜索时恢复完整列表
        ref.read(remoteBookProvider.notifier).updateFilter(null);
      } else {
        // 进入搜索模式时自动聚焦
        _searchFocusNode.requestFocus();
      }
    });
  }

  /// 搜索文本变化回调（对应原项目 onSearchTextChange）
  void _onSearchTextChanged(String newText) {
    ref.read(remoteBookProvider.notifier).updateFilter(newText);
  }

  /// 处理菜单选择
  void _handleMenuSelected(String value) {
    switch (value) {
      case 'sort_name':
        ref.read(remoteBookProvider.notifier).setSortKey(RemoteBookSort.name);
        _upPath();
        break;
      case 'sort_time':
        ref
            .read(remoteBookProvider.notifier)
            .setSortKey(RemoteBookSort.defaultSort);
        _upPath();
        break;
      case 'server_config':
        _showServersDialog();
        break;
      case 'help':
        // 对应原项目 menu_help -> showHelp("webDavBookHelp")
        _showHelp('webDavBookHelp');
        break;
      case 'log':
        // 对应原项目 menu_log -> showDialogFragment<AppLogDialog>()
        showDialog(
          context: context,
          builder: (context) => const AppLogDialog(),
        );
        break;
    }
  }

  /// 显示帮助对话框（对应原项目 showHelp）
  Future<void> _showHelp(String fileName) async {
    try {
      final mdText = await rootBundle.loadString(
        'assets/web/help/md/$fileName.md',
      );
      if (!mounted) return;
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

  /// 构建路径导航栏
  Widget _buildPathBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Row(
        children: [
          // 返回按钮
          IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: _dirList.isEmpty ? null : () => _goBackDir(),
          ),
          const SizedBox(width: 8),
          // 路径文本
          Expanded(
            child: Text(
              _buildPath(),
              style: Theme.of(context).textTheme.bodyMedium,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  /// 构建选择操作栏
  Widget _buildSelectActionBar(RemoteBookState state) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: Theme.of(context).colorScheme.primaryContainer,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text('已选择 ${state.selectedBooks.length} 项'),
          Row(
            children: [
              TextButton(
                onPressed: () =>
                    ref.read(remoteBookProvider.notifier).toggleSelectAll(),
                child: const Text('全选'),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: _isLoading
                    ? null
                    : () => _addToBookshelf(state.selectedBooks),
                child: const Text('加入书架'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 处理书籍点击
  void _handleBookTap(RemoteBook book) {
    if (book.isDir) {
      // 打开目录
      _openDir(book);
    } else if (book.isOnBookShelf) {
      // 已在书架，开始阅读（对应原项目 startRead Line 227-245）
      _startRead(book);
    } else {
      // 切换选择状态
      ref.read(remoteBookProvider.notifier).toggleSelection(book);
    }
  }

  /// 打开目录
  void _openDir(RemoteBook book) {
    _dirList.add(book);
    _upPath();
  }

  /// 添加到书架
  Future<void> _addToBookshelf(Set<RemoteBook> books) async {
    setState(() {
      _isLoading = true;
    });

    try {
      await ref.read(remoteBookProvider.notifier).addToBookshelf(books);

      // 清空选择
      ref.read(remoteBookProvider.notifier).toggleSelectAll();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('添加失败: $e')));
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  /// 确认重新加入书架
  Future<void> _confirmAddToBookshelfAgain(RemoteBook book) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认'),
        content: const Text('是否重新加入书架？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('确认'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      setState(() {
        _isLoading = true;
      });

      try {
        await ref.read(remoteBookProvider.notifier).addToBookshelf({book});
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('添加失败: $e')));
      } finally {
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
        }
      }
    }
  }

  /// 显示服务器配置对话框
  Future<void> _showServersDialog() async {
    await showDialog(
      context: context,
      builder: (context) => const ServersDialog(),
    );

    // 对话框关闭后重新初始化
    if (mounted) {
      _initData();
    }
  }

  /// 开始阅读（对应原项目 startRead Line 227-245）
  Future<void> _startRead(RemoteBook remoteBook) async {
    final downloadFileName = remoteBook.filename;

    // 检查是否是压缩文件（对应原项目 Line 229）
    if (!AppPattern.archiveFileRegex.hasMatch(downloadFileName)) {
      // 非压缩文件：直接获取 Book 对象并跳转阅读器（对应原项目 Line 230-231）
      try {
        final book = await appDb.bookDao.getBookByFileName(downloadFileName);

        if (!mounted) return;

        if (book != null) {
          // 跳转到阅读器（对应原项目 startReadBook）
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => ReadBookActivity(book: book),
            ),
          );
        } else {
          // 书籍不存在，显示提示
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('书籍未找到: $downloadFileName')));
        }
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('打开书籍失败: $e')));
      }
    } else {
      // 压缩文件处理逻辑（对应原项目 Line 233-244）
      final defaultBookTreeUri = AppConfig.instance.defaultBookTreeUri;

      if (defaultBookTreeUri == null || defaultBookTreeUri.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('请先配置书籍保存位置')));
        return;
      }

      // 检查压缩文件是否已下载到本地（对应原项目 Line 235-236）
      final downloadArchiveFile = File('$defaultBookTreeUri/$downloadFileName');
      final fileExists = await downloadArchiveFile.exists();

      if (!fileExists) {
        // 文件未下载，显示下载提示（对应原项目 Line 237-240）
        _showRemoteBookDownloadAlert(remoteBook);
      } else {
        // 文件已下载，处理压缩文件（对应原项目 Line 241-243）
        await _onArchiveFileClick(downloadArchiveFile);
      }
    }
  }

  /// 显示远程书籍下载提示（对应原项目 showRemoteBookDownloadAlert Line 210-225）
  void _showRemoteBookDownloadAlert(RemoteBook remoteBook) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('下载'),
        content: const Text('压缩文件未找到，是否重新加入书架？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              // 重新加入书架（对应原项目 Line 219-221）
              await ref.read(remoteBookProvider.notifier).addToBookshelf({
                remoteBook,
              });
              // 下载完成后递归调用 startRead
              _startRead(remoteBook);
            },
            child: const Text('确认'),
          ),
        ],
      ),
    );
  }

  /// 处理压缩文件点击（对应原项目 onArchiveFileClick）
  Future<void> _onArchiveFileClick(File archiveFile) async {
    try {
      if (!mounted) return;

      // 显示加载提示
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('正在解压...')));

      // 创建临时解压目录（对应原项目 ArchiveUtils.TEMP_PATH）
      final tempDir = Directory.systemTemp;
      final extractDir = Directory(
        '${tempDir.path}/ArchiveTemp/${archiveFile.path.split('/').last}',
      );

      if (!await extractDir.exists()) {
        await extractDir.create(recursive: true);
      }

      // 解压压缩文件（对应原项目 ArchiveUtils.deCompress）
      await ArchiveUtils.unzip(archiveFile.path, extractDir.path);

      // 查找解压后的书籍文件
      final bookFiles = <File>[];
      await for (final entity in extractDir.list(recursive: true)) {
        if (entity is File) {
          final ext = path.extension(entity.path).toLowerCase();
          // 检查是否为支持的书籍格式
          if ([
            '.txt',
            '.epub',
            '.pdf',
            '.mobi',
            '.azw3',
            '.umd',
          ].contains(ext)) {
            bookFiles.add(entity);
          }
        }
      }

      if (bookFiles.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('解压后未找到支持的书籍文件')));
        return;
      }

      // 导入所有找到的书籍文件
      int successCount = 0;
      for (final bookFile in bookFiles) {
        try {
          await LocalBookUtils.importFile(bookFile.path);
          successCount++;
        } catch (e) {
          // 忽略单个文件导入失败
        }
      }

      if (!mounted) return;

      if (successCount > 0) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('成功导入 $successCount 本书籍')));

        // 刷新列表
        _upPath();
      } else {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('书籍导入失败')));
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('解压失败: $e')));
    }
  }
}
