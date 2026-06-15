import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_selector/file_selector.dart';
import 'package:path/path.dart' as path;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:legado_flutter/data/entities/book.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/book_chapter.dart';
import 'package:legado_flutter/models/local_book/epub_file.dart';
import 'package:legado_flutter/models/local_book/local_book.dart';
import 'package:legado_flutter/ui/main/bookshelf/bookshelf_view_model.dart';
import 'package:legado_flutter/constants/constants.dart';
import 'package:legado_flutter/helpers/config/app_config.dart';
import 'package:legado_flutter/ui/book/read/open_read_book.dart';
import 'package:legado_flutter/utils/archive_utils.dart';

/// 路径栈条目 - 用于目录导航时保存上下文
class _PathEntry {
  final String dirPath;
  final String displayText;

  _PathEntry({required this.dirPath, required this.displayText});
}

/// 导入文件项数据模型 - 对应原项目 ImportBook.kt
class ImportBookItem {
  final String name;
  final String filePath;
  final bool isDir;
  final int size;
  final int lastModified;
  bool isOnBookShelf;

  ImportBookItem({
    required this.name,
    required this.filePath,
    required this.isDir,
    this.size = 0,
    this.lastModified = 0,
    this.isOnBookShelf = false,
  });

  /// 获取文件扩展名标签
  String get tag => isDir ? '' : name.substring(name.lastIndexOf('.') + 1);

  /// 格式化文件大小
  String get formatSize {
    if (size <= 0) return '';
    if (size < 1024) return '$size B';
    if (size < 1024 * 1024) return '${(size / 1024).toStringAsFixed(1)} KB';
    return '${(size / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  /// 格式化修改时间
  String get formatDate {
    if (lastModified <= 0) return '';
    final dt = DateTime.fromMillisecondsSinceEpoch(lastModified);
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
  }
}

/// 本地书籍导入界面 - 对应原项目 ImportBookActivity
/// 适配 iOS、Android 和 Windows 平台
class ImportBookScreen extends ConsumerStatefulWidget {
  const ImportBookScreen({super.key});

  @override
  ConsumerState<ImportBookScreen> createState() => _ImportBookScreenState();
}

class _ImportBookScreenState extends ConsumerState<ImportBookScreen> {
  // 支持的书籍格式
  final List<String> _supportedExtensions = [
    'txt',
    'epub',
    'pdf',
    'umd',
    'mobi',
    'azw3',
  ];

  // 文件列表
  List<ImportBookItem> _fileItems = [];

  // 选中的文件
  final Set<ImportBookItem> _selectedItems = {};

  // 当前目录路径栈（用于返回上级目录，存储每级的完整路径）
  final List<_PathEntry> _pathStack = [];

  // 当前根目录路径
  String? _rootPath;

  // 当前显示路径文本
  String _currentPathText = '';

  // 当前所在目录的完整路径
  String _currentDirPath = '';

  // 排序方式: 0=按名称, 1=按大小, 2=按时间
  int _sortMode = 0;

  // 搜索过滤关键词
  String _filterKey = '';

  // 是否正在扫描
  bool _isScanning = false;

  // 是否正在导入
  bool _isImporting = false;
  int _successCount = 0;
  int _failCount = 0;
  int _totalToImport = 0;

  // 是否为空状态（未选择目录）
  bool _isEmpty = true;

  @override
  void initState() {
    super.initState();
    _sortMode =
        AppConfig.instance.prefs.getInt(PreferKey.localBookImportSort) ?? 0;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('导入本地书籍'),
        actions: _buildMenuActions(),
        bottom: _rootPath != null ? _buildPathBar() : null,
      ),
      body: _isImporting
          ? _buildImportingView()
          : _isEmpty
          ? _buildEmptyView()
          : _buildFileListView(),
      bottomNavigationBar: _isEmpty || _isImporting
          ? null
          : _buildSelectActionBar(),
    );
  }

  /// 构建菜单项 - 对应原项目 import_book.xml
  List<Widget> _buildMenuActions() {
    return [
      // 选择文件夹 - 对应原项目 menu_select_folder
      IconButton(
        icon: const Icon(Icons.folder_open),
        onPressed: _pickDirectory,
        tooltip: '选择文件夹',
      ),
      // 排序 - 对应原项目 menu_sort
      PopupMenuButton<int>(
        icon: const Icon(Icons.sort),
        tooltip: '排序',
        onSelected: (value) {
          setState(() => _sortMode = value);
          AppConfig.instance.prefs.setInt(PreferKey.localBookImportSort, value);
          _sortFileItems();
        },
        itemBuilder: (context) => [
          PopupMenuItem(
            value: 0,
            child: Row(
              children: [
                if (_sortMode == 0)
                  const Icon(Icons.check, size: 18)
                else
                  const SizedBox(width: 18),
                const SizedBox(width: 8),
                const Text('按名称排序'),
              ],
            ),
          ),
          PopupMenuItem(
            value: 1,
            child: Row(
              children: [
                if (_sortMode == 1)
                  const Icon(Icons.check, size: 18)
                else
                  const SizedBox(width: 18),
                const SizedBox(width: 8),
                const Text('按大小排序'),
              ],
            ),
          ),
          PopupMenuItem(
            value: 2,
            child: Row(
              children: [
                if (_sortMode == 2)
                  const Icon(Icons.check, size: 18)
                else
                  const SizedBox(width: 18),
                const SizedBox(width: 8),
                const Text('按时间排序'),
              ],
            ),
          ),
        ],
      ),
      // 更多菜单
      PopupMenuButton<String>(
        icon: const Icon(Icons.more_vert),
        onSelected: (value) {
          switch (value) {
            case 'scan':
              _scanFolder();
              break;
            case 'import_file_name':
              _showImportFileNameDialog();
              break;
          }
        },
        itemBuilder: (context) => [
          // 扫描文件夹 - 对应原项目 menu_scan_folder
          const PopupMenuItem(
            value: 'scan',
            child: Row(
              children: [
                Icon(Icons.search, size: 18),
                SizedBox(width: 8),
                Text('智能扫描'),
              ],
            ),
          ),
          // 导入文件名 - 对应原项目 menu_import_file_name
          const PopupMenuItem(
            value: 'import_file_name',
            child: Row(
              children: [
                Icon(Icons.edit, size: 18),
                SizedBox(width: 8),
                Text('导入文件名'),
              ],
            ),
          ),
        ],
      ),
    ];
  }

  /// 构建路径栏 - 对应原项目 tvPath + tvGoBack
  PreferredSizeWidget? _buildPathBar() {
    return PreferredSize(
      preferredSize: const Size.fromHeight(40),
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            Expanded(
              child: Text(
                _currentPathText,
                style: TextStyle(
                  fontSize: 13,
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: 0.6),
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (_pathStack.isNotEmpty)
              TextButton(onPressed: _goBackDir, child: const Text('返回')),
          ],
        ),
      ),
    );
  }

  /// 构建空状态视图 - 未选择目录时显示
  Widget _buildEmptyView() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.menu_book,
              size: 80,
              color: Theme.of(
                context,
              ).colorScheme.primary.withValues(alpha: 0.3),
            ),
            const SizedBox(height: 24),
            const Text('请选择包含书籍文件的文件夹', style: TextStyle(fontSize: 16)),
            const SizedBox(height: 8),
            Text(
              '支持: ${_supportedExtensions.map((e) => e.toUpperCase()).join(', ')}',
              style: TextStyle(
                fontSize: 14,
                color: Theme.of(
                  context,
                ).colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 32),
            // 选择文件夹
            ElevatedButton.icon(
              onPressed: _pickDirectory,
              icon: const Icon(Icons.folder_open),
              label: const Text('选择文件夹'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 16,
                ),
              ),
            ),
            const SizedBox(height: 16),
            // 选择多个文件（备选方式）
            OutlinedButton.icon(
              onPressed: _pickMultipleFiles,
              icon: const Icon(Icons.library_books),
              label: const Text('选择多个文件'),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 16,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建文件列表视图 - 对应原项目 RecyclerView
  Widget _buildFileListView() {
    final filteredItems = _getFilteredItems();

    if (_isScanning) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('正在扫描...'),
          ],
        ),
      );
    }

    if (filteredItems.isEmpty) {
      return Center(
        child: Text(
          '没有找到书籍文件',
          style: TextStyle(
            color: Theme.of(
              context,
            ).colorScheme.onSurface.withValues(alpha: 0.6),
          ),
        ),
      );
    }

    return Column(
      children: [
        // 搜索过滤栏
        if (_rootPath != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: TextField(
              decoration: InputDecoration(
                hintText: '筛选 • 本地书籍',
                prefixIcon: const Icon(Icons.search, size: 20),
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onChanged: (value) {
                setState(() => _filterKey = value);
              },
            ),
          ),
        // 文件列表
        Expanded(
          child: ListView.builder(
            itemCount: filteredItems.length,
            itemBuilder: (context, index) {
              return _buildFileItem(filteredItems[index]);
            },
          ),
        ),
      ],
    );
  }

  /// 构建文件项 - 对应原项目 item_import_book.xml
  Widget _buildFileItem(ImportBookItem item) {
    return InkWell(
      onTap: () => _onItemTap(item),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Row(
          children: [
            // 左侧：图标或复选框
            SizedBox(width: 48, height: 60, child: _buildItemLeading(item)),
            // 右侧：文件信息
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    item.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 16),
                  ),
                  if (!item.isDir)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Row(
                        children: [
                          // 扩展名标签
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: Theme.of(
                                context,
                              ).colorScheme.primaryContainer,
                              borderRadius: BorderRadius.circular(2),
                            ),
                            child: Text(
                              item.tag.toUpperCase(),
                              style: TextStyle(
                                fontSize: 11,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onPrimaryContainer,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          // 文件大小
                          if (item.formatSize.isNotEmpty)
                            Text(
                              item.formatSize,
                              style: TextStyle(
                                fontSize: 12,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurface.withValues(alpha: 0.6),
                              ),
                            ),
                          const SizedBox(width: 12),
                          // 修改时间
                          if (item.formatDate.isNotEmpty)
                            Text(
                              item.formatDate,
                              style: TextStyle(
                                fontSize: 12,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurface.withValues(alpha: 0.6),
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建文件项左侧图标 - 对应原项目 ivIcon/cbSelect
  Widget _buildItemLeading(ImportBookItem item) {
    if (item.isDir) {
      // 文件夹图标
      return const Icon(Icons.folder, size: 28);
    } else if (item.isOnBookShelf) {
      // 已在书架上的图标 - 对应原项目 ic_book_has
      return const Icon(Icons.book, size: 28);
    } else {
      // 复选框
      return Checkbox(
        value: _selectedItems.contains(item),
        onChanged: (checked) {
          setState(() {
            if (checked == true) {
              _selectedItems.add(item);
            } else {
              _selectedItems.remove(item);
            }
          });
        },
      );
    }
  }

  /// 构建底部选择操作栏 - 对应原项目 SelectActionBar
  Widget _buildSelectActionBar() {
    final checkableCount = _fileItems
        .where((item) => !item.isDir && !item.isOnBookShelf)
        .length;
    final selectedCount = _selectedItems.length;

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 4,
            offset: const Offset(0, -1),
          ),
        ],
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            children: [
              // 全选/取消全选
              TextButton(
                onPressed: checkableCount > 0
                    ? () => _selectAll(selectedCount < checkableCount)
                    : null,
                child: Text(selectedCount < checkableCount ? '全选' : '取消全选'),
              ),
              // 反选
              TextButton(
                onPressed: checkableCount > 0 ? _revertSelection : null,
                child: const Text('反选'),
              ),
              const Spacer(),
              // 选中数量
              Text(
                '$selectedCount/$checkableCount',
                style: TextStyle(
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: 0.7),
                ),
              ),
              const SizedBox(width: 8),
              // 添加到书架按钮 - 对应原项目 selectActionBar 主按钮
              FilledButton(
                onPressed: selectedCount > 0 ? _addToBookshelf : null,
                child: const Text('加入书架'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 构建导入中视图
  Widget _buildImportingView() {
    final completed = _successCount + _failCount;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 24),
          Text('正在导入书籍... ($completed/$_totalToImport)'),
          const SizedBox(height: 16),
          if (completed > 0)
            Text(
              '成功: $_successCount, 失败: $_failCount',
              style: TextStyle(
                color: Theme.of(
                  context,
                ).colorScheme.onSurface.withValues(alpha: 0.7),
              ),
            ),
        ],
      ),
    );
  }

  // ==================== 文件操作 ====================

  /// 点击文件项 - 对应原项目 ImportBookAdapter.registerListener
  void _onItemTap(ImportBookItem item) {
    if (item.isDir) {
      // 进入子目录
      _enterDir(item);
    } else if (item.isOnBookShelf) {
      // 已在书架，点击开始阅读 - 对应原项目 startRead
      _startRead(item);
    } else {
      // 切换选中状态
      setState(() {
        if (_selectedItems.contains(item)) {
          _selectedItems.remove(item);
        } else {
          _selectedItems.add(item);
        }
      });
    }
  }

  /// 开始阅读已导入书籍 - 对应原项目 ImportBookActivity.startRead
  Future<void> _startRead(ImportBookItem item) async {
    if (!ArchiveUtils.isArchive(item.name)) {
      final book = await appDb.bookDao.getBookByFileName(item.name);
      if (book != null) {
        final filePath = item.filePath;
        if (book.bookUrl != filePath) {
          book.bookUrl = filePath;
          await appDb.bookDao.updateBook(book: book);
        }
        if (mounted) {
          openReadBook(context, book: book);
        }
      }
    } else {
      // 压缩包文件点击处理 - 对应原项目 onArchiveFileClick
      // 当前导入界面不支持压缩包格式，此处暂不处理
    }
  }

  /// 选择文件夹 - 对应原项目 menu_select_folder
  Future<void> _pickDirectory() async {
    try {
      final directoryPath = await getDirectoryPath();

      if (directoryPath != null) {
        _rootPath = directoryPath;
        _currentDirPath = directoryPath;
        _pathStack.clear();
        _currentPathText = path.basename(directoryPath) + path.separator;
        _selectedItems.clear();
        _isEmpty = false;
        await _loadDirectory(directoryPath);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('选择文件夹失败: $e')));
      }
    }
  }

  /// 选择多个文件（备选方式）
  Future<void> _pickMultipleFiles() async {
    try {
      final typeGroup = XTypeGroup(
        label: 'Books',
        extensions: _supportedExtensions,
      );

      final files = await openFiles(acceptedTypeGroups: [typeGroup]);

      if (files.isNotEmpty) {
        setState(() {
          _isImporting = true;
          _successCount = 0;
          _failCount = 0;
          _totalToImport = files.length;
        });

        // 导入期间暂停数据库 watch 监听，避免读写锁竞争
        ref.read(bookshelfProvider.notifier).stopListening();

        for (final file in files) {
          try {
            await _importFile(file.path);
            _successCount++;
          } catch (e) {
            _failCount++;
          }
          // 每导入一本后更新进度
          if (mounted) {
            setState(() {});
          }
        }

        // 导入完成后恢复监听并刷新书架
        ref.read(bookshelfProvider.notifier).startListening();
        await ref.read(bookshelfProvider.notifier).loadBooks();

        if (mounted) {
          setState(() => _isImporting = false);

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('导入完成: 成功 $_successCount 本, 失败 $_failCount 本'),
              duration: const Duration(seconds: 3),
            ),
          );

          if (_successCount > 0) {
            Navigator.pop(context, true);
          }
        }
      }
    } catch (e) {
      ref.read(bookshelfProvider.notifier).startListening();
      if (mounted) {
        setState(() => _isImporting = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('选择文件失败: $e')));
      }
    }
  }

  /// 加载目录内容 - 对应原项目 ImportBookViewModel.loadDoc
  Future<void> _loadDirectory(String dirPath) async {
    try {
      final dir = Directory(dirPath);
      if (!await dir.exists()) return;

      final items = <ImportBookItem>[];
      final entities = dir.listSync();

      for (final entity in entities) {
        final name = path.basename(entity.path);
        // 跳过隐藏文件
        if (name.startsWith('.')) continue;

        if (entity is Directory) {
          items.add(
            ImportBookItem(name: name, filePath: entity.path, isDir: true),
          );
        } else if (entity is File) {
          final ext = path.extension(entity.path).toLowerCase().substring(1);
          if (_supportedExtensions.contains(ext)) {
            // 检查是否已在书架
            bool onShelf = false;
            try {
              onShelf = await LocalBookUtils.isOnBookShelf(name);
            } catch (_) {}

            FileStat stat = await entity.stat();
            items.add(
              ImportBookItem(
                name: name,
                filePath: entity.path,
                isDir: false,
                size: stat.size,
                lastModified: stat.modified.millisecondsSinceEpoch,
                isOnBookShelf: onShelf,
              ),
            );
          }
        }
      }

      setState(() {
        _fileItems = items;
        _selectedItems.clear();
      });

      _sortFileItems();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('加载目录出错: $e')));
      }
    }
  }

  /// 进入子目录 - 对应原项目 nextDoc
  Future<void> _enterDir(ImportBookItem item) async {
    _pathStack.add(
      _PathEntry(dirPath: _currentDirPath, displayText: _currentPathText),
    );
    _currentDirPath = item.filePath;
    _currentPathText = _currentPathText + item.name + path.separator;
    await _loadDirectory(item.filePath);
  }

  /// 返回上级目录 - 对应原项目 goBackDir
  Future<void> _goBackDir() async {
    if (_pathStack.isNotEmpty) {
      final entry = _pathStack.removeLast();
      _currentDirPath = entry.dirPath;
      _currentPathText = entry.displayText;
      await _loadDirectory(entry.dirPath);
    }
  }

  /// 扫描文件夹（递归扫描所有子目录） - 对应原项目 ImportBookViewModel.scanDoc
  Future<void> _scanFolder() async {
    if (_rootPath == null && _fileItems.isEmpty) {
      // 先选择文件夹
      await _pickDirectory();
      if (_rootPath == null) return;
    }

    // 确定扫描的起始目录（扫描当前所在目录）
    final scanPath = _currentDirPath.isNotEmpty ? _currentDirPath : _rootPath!;

    setState(() => _isScanning = true);

    try {
      final items = <ImportBookItem>[];
      await _scanDirectoryRecursive(scanPath, items);

      if (mounted) {
        setState(() {
          _fileItems = items;
          _selectedItems.clear();
          _isScanning = false;
          _isEmpty = false;
          // 扫描后更新路径显示
          _currentPathText =
              '${path.basename(scanPath)}${path.separator}(扫描结果)';
          _pathStack.clear();
        });

        _sortFileItems();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isScanning = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('扫描文件夹出错: $e')));
      }
    }
  }

  /// 递归扫描目录 - 对应原项目 ImportBookViewModel.scanDoc
  Future<void> _scanDirectoryRecursive(
    String dirPath,
    List<ImportBookItem> items,
  ) async {
    try {
      final dir = Directory(dirPath);
      if (!await dir.exists()) return;

      final entities = dir.listSync();
      for (final entity in entities) {
        final name = path.basename(entity.path);
        // 跳过隐藏文件
        if (name.startsWith('.')) continue;

        if (entity is Directory) {
          // 递归扫描子目录
          await _scanDirectoryRecursive(entity.path, items);
        } else if (entity is File) {
          final ext = path.extension(entity.path).toLowerCase().substring(1);
          if (_supportedExtensions.contains(ext)) {
            // 检查是否已在书架
            bool onShelf = false;
            try {
              onShelf = await LocalBookUtils.isOnBookShelf(name);
            } catch (_) {}

            FileStat stat = await entity.stat();
            items.add(
              ImportBookItem(
                name: name,
                filePath: entity.path,
                isDir: false,
                size: stat.size,
                lastModified: stat.modified.millisecondsSinceEpoch,
                isOnBookShelf: onShelf,
              ),
            );
          }
        }
      }
    } catch (e) {
      // 忽略无法访问的目录
    }
  }

  /// 排序文件列表 - 对应原项目 ImportBookViewModel.dataFlow 的排序逻辑
  void _sortFileItems() {
    setState(() {
      _fileItems.sort((a, b) {
        // 目录始终排在前面
        if (a.isDir != b.isDir) {
          return a.isDir ? -1 : 1;
        }
        // 根据排序模式排序
        int result;
        switch (_sortMode) {
          case 1: // 按大小
            result = b.size.compareTo(a.size);
            break;
          case 2: // 按时间
            result = b.lastModified.compareTo(a.lastModified);
            break;
          default: // 按名称
            result = a.name.compareTo(b.name);
        }
        return result;
      });
    });
  }

  /// 获取过滤后的文件列表 - 对应原项目 filterKey 过滤逻辑
  List<ImportBookItem> _getFilteredItems() {
    if (_filterKey.isEmpty) return _fileItems;
    return _fileItems.where((item) => item.name.contains(_filterKey)).toList();
  }

  /// 全选/取消全选 - 对应原项目 ImportBookAdapter.selectAll
  void _selectAll(bool selectAll) {
    setState(() {
      if (selectAll) {
        for (final item in _fileItems) {
          if (!item.isDir && !item.isOnBookShelf) {
            _selectedItems.add(item);
          }
        }
      } else {
        _selectedItems.clear();
      }
    });
  }

  /// 反选 - 对应原项目 ImportBookAdapter.revertSelection
  void _revertSelection() {
    setState(() {
      for (final item in _fileItems) {
        if (!item.isDir && !item.isOnBookShelf) {
          if (_selectedItems.contains(item)) {
            _selectedItems.remove(item);
          } else {
            _selectedItems.add(item);
          }
        }
      }
    });
  }

  /// 添加到书架 - 对应原项目 ImportBookViewModel.addToBookshelf
  Future<void> _addToBookshelf() async {
    if (_selectedItems.isEmpty) return;

    print('=== ImportLocal: _addToBookshelf 开始 ===');
    setState(() {
      _isImporting = true;
      _successCount = 0;
      _failCount = 0;
      _totalToImport = _selectedItems.length;
    });
    print('=== ImportLocal: _totalToImport=$_totalToImport ===');

    // 导入期间暂停数据库 watch 监听，避免读写锁竞争
    ref.read(bookshelfProvider.notifier).stopListening();
    print('=== ImportLocal: stopListening 完成 ===');

    try {
      for (final item in _selectedItems.toList()) {
        try {
          print('=== ImportLocal: 开始 _importFile(${item.filePath}) ===');
          await _importFile(item.filePath);
          _successCount++;
          print('=== ImportLocal: _importFile 成功, _successCount=$_successCount ===');
        } catch (e) {
          _failCount++;
          print('=== ImportLocal: _importFile 失败, _failCount=$_failCount, error=$e ===');
        }
        // 每导入一本后更新进度
        if (mounted) {
          setState(() {});
          print('=== ImportLocal: setState 完成 ===');
        }
      }

      print('=== ImportLocal: 循环结束, 准备 startListening ===');
      if (mounted) {
        // 导入完成后恢复监听并刷新书架
        ref.read(bookshelfProvider.notifier).startListening();
        print('=== ImportLocal: startListening 完成 ===');
        await ref.read(bookshelfProvider.notifier).loadBooks();
        print('=== ImportLocal: loadBooks 完成 ===');

        setState(() {
          _isImporting = false;
          // 标记已导入的项为已在书架
          for (final item in _selectedItems) {
            item.isOnBookShelf = true;
          }
          _selectedItems.clear();
        });
        print('=== ImportLocal: 导入流程完成 ===');

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('导入完成: 成功 $_successCount 本, 失败 $_failCount 本'),
            duration: const Duration(seconds: 3),
          ),
        );

        if (_successCount > 0) {
          Navigator.pop(context, true);
        }
      }
    } catch (e) {
      // 外层异常保护：确保恢复监听和重置状态
      print('=== ImportLocal: 外层异常 $e ===');
      ref.read(bookshelfProvider.notifier).startListening();
      if (mounted) {
        setState(() {
          _isImporting = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('导入失败: $e')),
        );
      }
    }
  }

  /// 导入文件名规则对话框 - 对应原项目 alertImportFileName
  void _showImportFileNameDialog() {
    final controller = TextEditingController(
      text: AppConfig.instance.bookImportFileName ?? '',
    );

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('导入文件名'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '使用js处理文件名变量src，将书名作者分别赋值到变量name author',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                maxLines: 5,
                decoration: const InputDecoration(
                  hintText: 'js',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              AppConfig.instance.bookImportFileName = controller.text;
              Navigator.pop(context);
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  /// 导入单个文件
  Future<void> _importFile(String filePath) async {
    final fileName = path.basenameWithoutExtension(filePath);
    final extension = path.extension(filePath).toLowerCase();
    print('=== _importFile: 开始导入 $fileName$extension ===');

    // 0. 将文件复制到应用内部存储（应用只操作内部数据，不依赖外部路径）
    print('=== _importFile: 获取内部目录... ===');
    final internalDir = await _getInternalBooksDir()
        .timeout(const Duration(seconds: 10));
    print('=== _importFile: 内部目录=${internalDir.path} ===');
    final internalPath = path.join(internalDir.path, '$fileName$extension');
    int index = 1;
    String finalInternalPath = internalPath;
    while (await File(finalInternalPath).exists()
        .timeout(const Duration(seconds: 5))) {
      finalInternalPath = path.join(
        internalDir.path,
        '$fileName($index)$extension',
      );
      index++;
    }
    print('=== _importFile: 开始复制文件... ===');
    await File(filePath)
        .copy(finalInternalPath)
        .timeout(const Duration(seconds: 30));
    print('=== _importFile: 文件复制完成 -> $finalInternalPath ===');

    // 1. 先解析章节列表（对应原项目 LocalBook.getChapterList）
    //    创建一个临时 Book 用于章节解析（使用内部路径）
    final tempBook = Book(
      bookUrl: finalInternalPath,
      name: fileName,
      origin: BookType.localTag,
      originName: fileName,
    );
    List<BookChapter> chapters = [];
    try {
      print('=== _importFile: 开始解析章节列表... ===');
      chapters = await LocalBookUtils.getChapterList(tempBook)
          .timeout(const Duration(seconds: 60));
      print('=== _importFile: 章节解析完成, 章节数=${chapters.length} ===');
    } catch (e) {
      print('=== _importFile: 解析章节列表失败: $e ===');
    }

    // 2. 尝试解析文件元数据获取作者
    String author = '未知作者';
    try {
      if (extension == '.epub') {
        await EpubFile.parseUpBookInfo(tempBook)
            .timeout(const Duration(seconds: 30));
        if (tempBook.author.isNotEmpty && tempBook.author != '未知作者') {
          author = tempBook.author;
        }
      }
    } catch (e) {
      print('=== _importFile: 解析文件元数据失败: $e ===');
    }

    // 3. 创建 Book 对象（bookUrl 指向内部副本）
    final book = Book(
      bookUrl: finalInternalPath,
      name: fileName,
      author: author,
      origin: BookType.localTag,
      originName: fileName,
      type: _getBookType(extension) | BookType.local,
      coverUrl: null,
      intro: null,
      totalChapterNum: chapters.length,
      durChapterIndex: 0,
      durChapterPos: 0,
      durChapterTime: DateTime.now().millisecondsSinceEpoch,
      canUpdate: false,
    );

    // 4. 先保存书籍到数据库（使用 insertBookDirect 避免 transaction 死锁）
    print('=== _importFile: 保存书籍到数据库... ===');
    try {
      await appDb.bookDao.insertBookDirect(book)
          .timeout(const Duration(seconds: 10));
      print('=== _importFile: 书籍保存完成 ===');
    } catch (e) {
      print('=== _importFile: 保存书籍超时或失败: $e ===');
    }

    // 5. 保存章节到数据库
    if (chapters.isNotEmpty) {
      for (final chapter in chapters) {
        chapter.bookUrl = finalInternalPath;
      }
      print('=== _importFile: 保存章节到数据库... ===');
      try {
        await appDb.bookChapterDao.insertChaptersDirect(chapters)
            .timeout(const Duration(seconds: 10));
        print('=== _importFile: 章节保存完成 ===');
      } catch (e) {
        print('=== _importFile: 保存章节超时或失败: $e ===');
      }
      try {
        final savedBook = await appDb.bookDao
            .getBook(finalInternalPath)
            .timeout(const Duration(seconds: 5));
        if (savedBook != null &&
            savedBook.totalChapterNum != chapters.length) {
          savedBook.totalChapterNum = chapters.length;
          await appDb.bookDao
              .updateBookDirect(savedBook)
              .timeout(const Duration(seconds: 5));
        }
      } catch (e) {
        print('=== _importFile: 更新书籍章节数超时或失败: $e ===');
      }
    }
    print('=== _importFile: 导入完成 $fileName ===');
  }

  /// 获取内部存储的书籍存放目录
  Future<Directory> _getInternalBooksDir() async {
    final docsDir = await getApplicationDocumentsDirectory();
    final booksDir = Directory(path.join(docsDir.path, 'imported_books'));
    if (!await booksDir.exists()) {
      await booksDir.create(recursive: true);
    }
    return booksDir;
  }

  /// 根据扩展名获取书籍类型
  int _getBookType(String extension) {
    switch (extension.toLowerCase()) {
      case '.txt':
        return BookType.text;
      case '.epub':
        return BookType.text;
      case '.pdf':
        return BookType.image;
      case '.mobi':
      case '.azw':
      case '.azw3':
        return BookType.text;
      case '.umd':
        return BookType.text;
      default:
        return BookType.text;
    }
  }
}
