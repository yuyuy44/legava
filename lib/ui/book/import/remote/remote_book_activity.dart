import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/constants/app_pattern.dart'; // archiveFileRegex
import 'package:legava/data/app_database.dart'; // appDb
import 'package:legava/helpers/config/app_config.dart'; // AppConfig
import 'package:legava/helpers/config/local_config.dart'; // LocalConfig
import 'package:legava/view_models/local_book.dart'; // LocalBookUtils
import 'package:legava/models/remote/remote_book.dart';
import 'package:legava/ui/about/app_log_dialog.dart'; // AppLogDialog
import 'package:legava/ui/widget/dialog/text_dialog.dart'; // TextDialog
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/utils/archive_utils.dart'; // ArchiveUtils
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
      unawaited(_initData());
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
        unawaited(_showHelp('webDavBookHelp'));
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppI18n.tFormat('init_failed_arg', [e]))),
      );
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
    unawaited(
      ref
          .read(remoteBookProvider.notifier)
          .loadRemoteBookList(_dirList.isNotEmpty ? _dirList.last.path : null)
          .then((_) {
            if (mounted) {
              setState(() {
                _isLoading = false;
              });
            }
          }),
    );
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
                decoration: InputDecoration(
                  hintText: 'screen_remote_book'.getString(context),
                  border: InputBorder.none,
                  // AppBar 背景是 primaryColor，提示文字按 primaryColor 取色
                  hintStyle: TextStyle(
                    color: Theme.of(context).appBarTheme.foregroundColor
                        ?.withValues(alpha: 0.7),
                  ),
                ),
                // 不能用 textTheme.bodyLarge：那是按「页面背景」取色的，
                // 浅色主题下是深色文字，压在深色的 AppBar 上看不清
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: Theme.of(context).appBarTheme.foregroundColor,
                ),
                onChanged: _onSearchTextChanged,
              )
            : Text('remote_book'.getString(context)),
        actions: [
          // 搜索按钮（对应原项目 SearchView）
          IconButton(
            icon: Icon(_isSearching ? Icons.close : Icons.search),
            tooltip: 'search'.getString(context),
            onPressed: _toggleSearch,
          ),
          // 刷新按钮（对应原项目 menu_refresh）
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'refresh'.getString(context),
            onPressed: _isLoading ? null : _upPath,
          ),
          // 排序菜单（对应原项目 menu_sort）
          PopupMenuButton<String>(
            onSelected: (value) => _handleMenuSelected(value),
            itemBuilder: (context) => [
              // 排序子菜单（对应原项目 menu_sort 的 submenu）
              PopupMenuItem<String>(
                value: 'sort_name',
                child: Text('sort_by_name'.getString(context)),
              ),
              PopupMenuItem<String>(
                value: 'sort_time',
                child: Text('sort_by_time'.getString(context)),
              ),
              const PopupMenuDivider(),
              // 服务器配置（对应原项目 menu_server_config）
              PopupMenuItem<String>(
                value: 'server_config',
                child: Text('server_config'.getString(context)),
              ),
              // 帮助（对应原项目 menu_help）
              PopupMenuItem<String>(
                value: 'help',
                child: Text('help'.getString(context)),
              ),
              // 日志（对应原项目 menu_log）
              PopupMenuItem<String>(
                value: 'log',
                child: Text('log'.getString(context)),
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
                      'no_books'.getString(context),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyLarge
                          ?.copyWith(color: Theme.of(context).disabledColor),
                    ),
                  )
                // 原项目 RemoteBookActivity 用 refreshProgressBar 表达加载，
                // 刷新走菜单项。此处**保留下拉刷新**：手势刷新更符合移动端习惯，
                // 属合理且更优的增强，予以保留。
                : RefreshIndicator(
                    onRefresh: () async => _upPath(),
                    child: ListView.builder(
                      itemCount: state.books.length,
                      itemBuilder: (context, index) {
                        final book = state.books[index];
                        final isSelected = state.selectedBooks.contains(book);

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
        unawaited(_showServersDialog());
        break;
      case 'help':
        // 对应原项目 menu_help -> showHelp("webDavBookHelp")
        unawaited(_showHelp('webDavBookHelp'));
        break;
      case 'log':
        // 对应原项目 menu_log -> showDialogFragment<AppLogDialog>()
        unawaited(
          showDialog(
            context: context,
            builder: (context) => const AppLogDialog(),
          ),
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
      final helpTitle = 'help'.getString(context);
      unawaited(
        showDialog(
          context: context,
          builder: (context) => TextDialog(
            title: helpTitle,
            content: mdText,
            mode: TextDialogMode.md,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppI18n.tFormat('load_help_failed', [e]))),
      );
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
          Text(
            AppI18n.tFormat('selected_count_items', [
              '${state.selectedBooks.length}',
            ]),
          ),
          Row(
            children: [
              TextButton(
                onPressed: () =>
                    ref.read(remoteBookProvider.notifier).toggleSelectAll(),
                child: Text('select_all'.getString(context)),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: _isLoading
                    ? null
                    : () => _addToBookshelf(state.selectedBooks),
                child: Text('add_to_bookshelf'.getString(context)),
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
      unawaited(_startRead(book));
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppI18n.tFormat('add_failed_arg', [e]))),
      );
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
      builder: (dialogContext) => AlertDialog(
        title: Text('sure'.getString(dialogContext)),
        content: Text(
          'add_to_bookshelf_again_confirm'.getString(dialogContext),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text('cancel'.getString(dialogContext)),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text('confirm'.getString(dialogContext)),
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppI18n.tFormat('add_failed_arg', [e]))),
        );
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
      unawaited(_initData());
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
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppI18n.tFormat('book_not_found_arg', [downloadFileName]),
              ),
            ),
          );
        }
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppI18n.tFormat('open_book_failed_arg', [e]))),
        );
      }
    } else {
      // 压缩文件处理逻辑（对应原项目 Line 233-244）
      final defaultBookTreeUri = AppConfig.instance.defaultBookTreeUri;

      if (defaultBookTreeUri == null || defaultBookTreeUri.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppI18n.t('config_book_storage_first'))),
        );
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
    unawaited(
      showDialog(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text('draw'.getString(dialogContext)),
          content: Text('archive_not_found'.getString(dialogContext)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text('cancel'.getString(dialogContext)),
            ),
            TextButton(
              onPressed: () async {
                Navigator.pop(dialogContext);
                // 重新加入书架（对应原项目 Line 219-221）
                await ref.read(remoteBookProvider.notifier).addToBookshelf({
                  remoteBook,
                });
                // 下载完成后递归调用 startRead
                unawaited(_startRead(remoteBook));
              },
              child: Text('confirm'.getString(dialogContext)),
            ),
          ],
        ),
      ),
    );
  }

  /// 处理压缩文件点击（对应原项目 onArchiveFileClick）
  Future<void> _onArchiveFileClick(File archiveFile) async {
    try {
      if (!mounted) return;

      // 显示加载提示
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(AppI18n.t('extracting'))));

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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppI18n.t('no_book_in_archive'))),
        );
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppI18n.tFormat('import_success_count_arg', ['$successCount']),
            ),
          ),
        );

        // 刷新列表
        _upPath();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppI18n.t('book_import_failed'))),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppI18n.tFormat('extract_failed_arg', [e]))),
      );
    }
  }
}
