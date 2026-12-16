import 'package:legava/generated/i18n_keys.dart';

import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:file_drop/file_selector.dart';
import 'package:legava/ui/file/internal_directory_picker.dart';
import 'package:legava/ui/file/file_picker_dialog.dart';
import 'package:legava/ui/file/handle_file_contract.dart';
import 'package:legava/ui/widget/shared_file_drop_target.dart'
    show handleNonBookDropToSharedFiles;
import 'package:flutter_localization/flutter_localization.dart';
import 'package:path/path.dart' as path;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/utils/convert_extensions.dart'; // ConvertUtils.formatFileSize
import 'package:legava/view_models/local_book.dart';
import 'package:legava/ui/main/bookshelf/bookshelf_view_model.dart';
import 'package:legava/constants/constants.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/ui/book/read/open_read_book.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/utils/archive_utils.dart';
import 'package:legava/utils/book_import_helper.dart';
import 'package:legava/utils/color_utils.dart';
import 'package:legava/ui/widget/book_file_drop_target.dart'; // 外部文件拖入
import 'package:legava/utils/alphanum_comparator.dart'; // AlphanumComparator（自然排序）
import 'package:legava/utils/app_toast.dart';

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
  ///
  /// 原项目 `ImportBook`（`ImportBook.kt`）只有 `size`，格式化统一由
  /// `ConvertUtils.formatFileSize` 做（`ImportBookAdapter.kt:56`）。
  /// 改前这里自己写了一份 `B/KB/MB` + `toStringAsFixed(1)`，且 `size <= 0`
  /// 返回空串（原项目对 0 返回 `"0"`）。
  String get formatSize => ConvertUtils.formatFileSize(size);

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

  /// 目录浏览可见的压缩包格式（rar/7z 暂不支持解码，不展示）。
  static const List<String> _archiveExtensions = [
    'zip',
    'tar',
    'tar.gz',
    'tgz',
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

  // 过滤结果缓存：使用 identical() 引用比较 + key 缓存，避免 build() 中多次调用
  // _getFilteredItems() 导致重复 O(N) 过滤
  List<ImportBookItem>? _filterCacheRef;
  List<ImportBookItem>? _filterCacheValue;
  String _filterCacheKey = '\x00';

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
    // 支持从外部（文件管理器 / 其他 App）拖入文件导入，桌面与移动端均可用。
    // 与书架页共用 BookFileDropTarget，保证两处拖放行为一致。
    return BookFileDropTarget(
      // 非书籍文件（源/字体/zip 等）不能静默丢弃，统一走接收窗口
      onNonBookFiles: handleNonBookDropToSharedFiles,
      // 导入完成后重载当前目录，使新导入的文件立即可见
      // （修复：此前拖入成功后列表不刷新）
      onImported: (_) async {
        if (_currentDirPath.isNotEmpty) {
          await _loadDirectory(_currentDirPath);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text('import_local_book'.getString(context)),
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
      ),
    );
  }

  /// 构建菜单项 - 对应原项目 import_book.xml
  List<Widget> _buildMenuActions() {
    return [
      // 选择文件夹 - 对应原项目 menu_select_folder
      // iOS 走应用内文件管理器（系统文件管理器不支持选文件夹）
      IconButton(
        icon: const Icon(Icons.folder_open),
        onPressed: _showImportSourceDialog,
        tooltip: 'select_file'.getString(context),
      ),
      // 排序 - 对应原项目 menu_sort
      PopupMenuButton<int>(
        icon: const Icon(Icons.sort),
        tooltip: 'sort'.getString(context),
        onSelected: (value) {
          setState(() => _sortMode = value);
          unawaited(
            AppConfig.instance.prefs.setInt(
              PreferKey.localBookImportSort,
              value,
            ),
          );
          _sortFileItems();
        },
        itemBuilder: (context) => [
          PopupMenuItem(
            value: 0,
            child: Row(
              children: [
                if (_sortMode == 0)
                  Icon(
                    Icons.check,
                    size: 18,
                    color: ColorUtils.popupMenuForeground(Theme.of(context)),
                  )
                else
                  const SizedBox(width: 18),
                const SizedBox(width: 8),
                Text('sort_by_name'.getString(context)),
              ],
            ),
          ),
          PopupMenuItem(
            value: 1,
            child: Row(
              children: [
                if (_sortMode == 1)
                  Icon(
                    Icons.check,
                    size: 18,
                    color: ColorUtils.popupMenuForeground(Theme.of(context)),
                  )
                else
                  const SizedBox(width: 18),
                const SizedBox(width: 8),
                Text('sort_by_size'.getString(context)),
              ],
            ),
          ),
          PopupMenuItem(
            value: 2,
            child: Row(
              children: [
                if (_sortMode == 2)
                  Icon(
                    Icons.check,
                    size: 18,
                    color: ColorUtils.popupMenuForeground(Theme.of(context)),
                  )
                else
                  const SizedBox(width: 18),
                const SizedBox(width: 8),
                Text('sort_by_time'.getString(context)),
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
              unawaited(_scanFolder());
              break;
            case 'import_file_name':
              unawaited(_showImportFileNameDialog());
              break;
          }
        },
        itemBuilder: (context) => [
          // 扫描文件夹 - 对应原项目 menu_scan_folder
          PopupMenuItem(
            value: 'scan',
            child: Row(
              children: [
                Icon(
                  Icons.search,
                  size: 18,
                  color: ColorUtils.popupMenuForeground(Theme.of(context)),
                ),
                const SizedBox(width: 8),
                Text('scan_folder'.getString(context)),
              ],
            ),
          ),
          // 导入文件名 - 对应原项目 menu_import_file_name
          PopupMenuItem(
            value: 'import_file_name',
            child: Row(
              children: [
                Icon(
                  Icons.edit,
                  size: 18,
                  color: ColorUtils.popupMenuForeground(Theme.of(context)),
                ),
                const SizedBox(width: 8),
                Text('import_file_name'.getString(context)),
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
                  color: Theme.of(context).colorScheme.onSurface
                      .withValues(alpha: 0.6),
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (_pathStack.isNotEmpty)
              TextButton(
                onPressed: _goBackDir,
                child: Text('text_return'.getString(context)),
              ),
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
              color: Theme.of(context).colorScheme.primary
                  .withValues(alpha: 0.3),
            ),
            const SizedBox(height: 24),
            Text(
              'select_local_book_folder'.getString(context),
              style: const TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 8),
            Text(
              I18nFmt.localBookSupportFormatsArg(
                _supportedExtensions.map((e) => e.toUpperCase()).join(', '),
              ),
              style: TextStyle(
                fontSize: 14,
                color: Theme.of(context).colorScheme.onSurface
                    .withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 32),
            // 导入文件（对齐原项目：单入口弹出来源选择窗口，
            // 可选系统文件管理器 / 内部文件管理器，目录同理）
            ElevatedButton.icon(
              onPressed: _showImportSourceDialog,
              icon: const Icon(Icons.file_open),
              label: Text('select_file'.getString(context)),
              style: ElevatedButton.styleFrom(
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
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text('scanning'.getString(context)),
          ],
        ),
      );
    }

    if (filteredItems.isEmpty) {
      return Center(
        child: Text(
          'no_book_files_found'.getString(context),
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface
                .withValues(alpha: 0.6),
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
                hintText: 'screen_local_book'.getString(context),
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
                              color: Theme.of(context)
                                  .colorScheme
                                  .primaryContainer,
                              borderRadius: BorderRadius.circular(2),
                            ),
                            child: Text(
                              item.tag.toUpperCase(),
                              style: TextStyle(
                                fontSize: 11,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onPrimaryContainer,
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
                                color: Theme.of(context).colorScheme.onSurface
                                    .withValues(alpha: 0.6),
                              ),
                            ),
                          const SizedBox(width: 12),
                          // 修改时间
                          if (item.formatDate.isNotEmpty)
                            Text(
                              item.formatDate,
                              style: TextStyle(
                                fontSize: 12,
                                color: Theme.of(context).colorScheme.onSurface
                                    .withValues(alpha: 0.6),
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

    return DecoratedBox(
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
                child: Text(
                  selectedCount < checkableCount
                      ? 'select_all'.getString(context)
                      : 'cancel_select_all'.getString(context),
                ),
              ),
              // 反选
              TextButton(
                onPressed: checkableCount > 0 ? _revertSelection : null,
                child: Text('revert_selection'.getString(context)),
              ),
              const Spacer(),
              // 选中数量
              Text(
                '$selectedCount/$checkableCount',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface
                      .withValues(alpha: 0.7),
                ),
              ),
              const SizedBox(width: 8),
              // 添加到书架按钮 - 对应原项目 selectActionBar 主按钮
              FilledButton(
                onPressed: selectedCount > 0 ? _addToBookshelf : null,
                child: Text('add_to_bookshelf'.getString(context)),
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
          Text(
            I18nFmt.importingBooksProgressArg('$completed', '$_totalToImport'),
          ),
          const SizedBox(height: 16),
          if (completed > 0)
            Text(
              I18nFmt.importProgressSummaryArg('$_successCount', '$_failCount'),
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface
                    .withValues(alpha: 0.7),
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
      unawaited(_enterDir(item));
    } else if (_isSupportedArchive(item.name)) {
      unawaited(_openArchive(item));
    } else if (item.isOnBookShelf) {
      // 已在书架，点击开始阅读 - 对应原项目 startRead
      unawaited(_startRead(item));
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
          unawaited(openReadBook(context, book: book));
        }
      }
    }
  }

  static bool _isSupportedArchive(String fileName) {
    final lower = fileName.toLowerCase();
    return _archiveExtensions.any((ext) => lower.endsWith('.$ext'));
  }

  /// 打开压缩包内的书籍：一本直接阅读，多本让用户选择。
  ///
  /// 对应原项目 BaseImportBookActivity.onArchiveFileClick。
  Future<void> _openArchive(ImportBookItem item) async {
    List<File>? extracted;
    try {
      extracted = await ArchiveUtils.deCompress(
        File(item.filePath),
        filter: isSupportedBookFile,
      );
      final files = extracted.toList()
        ..sort(
          (a, b) => AlphanumComparator.compare(
            path.basename(a.path),
            path.basename(b.path),
          ),
        );
      if (files.isEmpty) {
        if (mounted) {
          AppToast.showMessage(AppI18n.t('unsupported_archive_or_empty'));
        }
        return;
      }

      if (files.length == 1) {
        await _openArchiveBook(item.filePath, path.basename(files.first.path));
        return;
      }

      if (!mounted) return;
      final selected = await showDialog<String>(
        context: context,
        builder: (context) => SimpleDialog(
          title: Text(path.basename(item.filePath)),
          children: [
            for (final file in files)
              SimpleDialogOption(
                onPressed: () =>
                    Navigator.pop(context, path.basename(file.path)),
                child: Text(path.basename(file.path)),
              ),
          ],
        ),
      );
      if (selected != null && mounted) {
        await _openArchiveBook(item.filePath, selected);
      }
    } catch (e) {
      if (mounted) {
        AppToast.showMessage(I18nFmt.processFileFailedFormat(e));
      }
    } finally {
      final tempDir = extracted?.isEmpty == false
          ? extracted!.first.parent
          : null;
      if (tempDir != null) {
        try {
          if (await tempDir.exists()) await tempDir.delete(recursive: true);
        } catch (_) {}
      }
    }
  }

  Future<void> _openArchiveBook(String archivePath, String fileName) async {
    final books = await LocalBookUtils.importArchiveFile(
      archivePath,
      null,
      (name) => path.basename(name) == fileName,
    );
    if (books.isEmpty || !mounted) return;
    unawaited(openReadBook(context, book: books.first));
  }

  /// 导入来源选择窗口（对齐原项目 HandleFileActivity）
  ///
  /// 单入口：系统/内部文件管理器选文件，或系统/内部文件管理器选文件夹。
  /// 文件走多文件导入，文件夹走目录浏览。
  Future<void> _showImportSourceDialog() async {
    final choice = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('select_file'.getString(context)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.folder_open),
              title: Text('sys_file_picker'.getString(context)),
              onTap: () => Navigator.pop(context, 0),
            ),
            ListTile(
              leading: const Icon(Icons.storage),
              title: Text('app_file_picker'.getString(context)),
              onTap: () => Navigator.pop(context, 1),
            ),
          ],
        ),
      ),
    );
    switch (choice) {
      case 0:
        await _pickMultipleFiles();
      case 1:
        await _pickInternalFiles();
    }
  }

  /// 内部文件管理器选文件（对应原项目 App 文件选择器）
  Future<void> _pickInternalFiles() async {
    final path = await showDialog<String>(
      context: context,
      builder: (context) => FilePickerDialog(
        mode: HandleFileContract.file,
        allowExtensions: _supportedExtensions,
        callback: _FilePickerCallback((p) => Navigator.pop(context, p)),
      ),
    );
    if (path != null) await _importFile(path);
  }

  /// 选择文件夹 - 对应原项目 menu_select_folder
  Future<void> _pickDirectory() async {
    try {
      final directoryPath = await pickDirectory(context);

      if (directoryPath != null) await _openDirectory(directoryPath);
    } catch (e) {
      if (mounted) {
        AppToast.showMessage(I18nFmt.selectFolderFailedArg(e));
      }
    }
  }

  /// 打开目录作为浏览根（系统/内部选择器共用）
  Future<void> _openDirectory(String directoryPath) async {
    _rootPath = directoryPath;
    _currentDirPath = directoryPath;
    _pathStack.clear();
    _currentPathText = path.basename(directoryPath) + path.separator;
    _selectedItems.clear();
    _isEmpty = false;
    await _loadDirectory(directoryPath);
  }

  /// 选择多个文件（备选方式）
  Future<void> _pickMultipleFiles() async {
    try {
      // iOS/macOS 只认 UTI，file_selector 在这两个平台会忽略 extensions；
      // 只给 extensions 会抛「should either allow all files, or have a
      // non-empty uniformTypeIdentifiers」。public.data 覆盖所有文件，
      // 具体格式由 _supportedExtensions 在导入时再筛。
      final typeGroup = XTypeGroup(
        label: 'Books',
        extensions: _supportedExtensions,
        uniformTypeIdentifiers: const ['public.data'],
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
        ref.read(bookshelfViewModelProvider.notifier).stopListening();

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
        ref.read(bookshelfViewModelProvider.notifier).startListening();
        await ref.read(bookshelfViewModelProvider.notifier).loadBooks();

        if (mounted) {
          setState(() => _isImporting = false);

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                I18nFmt.importCompleteArg('$_successCount', '$_failCount'),
              ),
              duration: const Duration(seconds: 3),
            ),
          );

          if (_successCount > 0) {
            Navigator.pop(context, true);
          }
        }
      }
    } catch (e) {
      ref.read(bookshelfViewModelProvider.notifier).startListening();
      if (mounted) {
        setState(() => _isImporting = false);
        AppToast.showMessage(I18nFmt.selectFileFailedArg(e));
      }
    }
  }

  /// 加载目录内容 - 对应原项目 ImportBookViewModel.loadDoc
  Future<void> _loadDirectory(String dirPath) async {
    try {
      final dir = Directory(dirPath);
      if (!await dir.exists()) return;

      final items = <ImportBookItem>[];
      final entities = await dir.list().toList();

      for (final entity in entities) {
        final name = path.basename(entity.path);
        // 跳过隐藏文件
        if (name.startsWith('.')) continue;

        if (entity is Directory) {
          items.add(
            ImportBookItem(name: name, filePath: entity.path, isDir: true),
          );
        } else if (entity is File) {
          final lowerPath = entity.path.toLowerCase();
          final ext = path.extension(lowerPath).substring(1);
          final isBook = _supportedExtensions.contains(ext);
          final isArchive = _archiveExtensions.any(
            (archiveExt) => lowerPath.endsWith('.$archiveExt'),
          );
          if (isBook || isArchive) {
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
        AppToast.showMessage(I18nFmt.loadDirErrorArg(e));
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
              '${path.basename(scanPath)}${path.separator}${AppI18n.t('scan_result_suffix')}';
          _pathStack.clear();
        });

        _sortFileItems();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isScanning = false);
        AppToast.showMessage(I18nFmt.scanFolderErrorArg(e));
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

      final entities = await dir.list().toList();
      for (final entity in entities) {
        final name = path.basename(entity.path);
        // 跳过隐藏文件
        if (name.startsWith('.')) continue;

        if (entity is Directory) {
          // 递归扫描子目录
          await _scanDirectoryRecursive(entity.path, items);
        } else if (entity is File) {
          final lowerPath = entity.path.toLowerCase();
          final ext = path.extension(lowerPath).substring(1);
          final isBook = _supportedExtensions.contains(ext);
          final isArchive = _archiveExtensions.any(
            (archiveExt) => lowerPath.endsWith('.$archiveExt'),
          );
          if (isBook || isArchive) {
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
          default: // 按名称（自然排序，对应原项目 compareBy(AlphanumComparator) { it.name }）
            result = AlphanumComparator.compare(a.name, b.name);
        }
        return result;
      });
    });
  }

  /// 获取过滤后的文件列表 - 对应原项目 filterKey 过滤逻辑
  ///
  /// 使用 identical() 引用比较 + key 缓存，避免 build() 中多次调用导致重复 O(N) 过滤
  List<ImportBookItem> _getFilteredItems() {
    if (identical(_filterCacheRef, _fileItems) &&
        _filterCacheKey == _filterKey &&
        _filterCacheValue != null) {
      return _filterCacheValue!;
    }
    _filterCacheRef = _fileItems;
    _filterCacheKey = _filterKey;
    if (_filterKey.isEmpty) {
      _filterCacheValue = _fileItems;
    } else {
      _filterCacheValue = _fileItems
          .where((item) => item.name.contains(_filterKey))
          .toList();
    }
    return _filterCacheValue!;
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

    setState(() {
      _isImporting = true;
      _successCount = 0;
      _failCount = 0;
      _totalToImport = _selectedItems.length;
    });

    // 导入期间暂停数据库 watch 监听，避免读写锁竞争
    ref.read(bookshelfViewModelProvider.notifier).stopListening();

    try {
      for (final item in _selectedItems.toList()) {
        try {
          await _importFile(item.filePath);
          _successCount++;
        } catch (e) {
          _failCount++;
        }
        // 每导入一本后更新进度
        if (mounted) {
          setState(() {});
        }
      }

      if (mounted) {
        // 导入完成后恢复监听并刷新书架
        ref.read(bookshelfViewModelProvider.notifier).startListening();
        await ref.read(bookshelfViewModelProvider.notifier).loadBooks();

        setState(() {
          _isImporting = false;
          // 标记已导入的项为已在书架
          for (final item in _selectedItems) {
            item.isOnBookShelf = true;
          }
          _selectedItems.clear();
        });

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              I18nFmt.importCompleteArg('$_successCount', '$_failCount'),
            ),
            duration: const Duration(seconds: 3),
          ),
        );

        if (_successCount > 0) {
          Navigator.pop(context, true);
        }
      }
    } catch (e) {
      // 外层异常保护：确保恢复监听和重置状态
      ref.read(bookshelfViewModelProvider.notifier).startListening();
      if (mounted) {
        setState(() {
          _isImporting = false;
        });
        AppToast.showMessage(I18nFmt.importFailedArg(e));
      }
    }
  }

  /// 导入文件名规则对话框 - 对应原项目 alertImportFileName
  Future<void> _showImportFileNameDialog() async {
    final controller = TextEditingController(
      text: AppConfig.instance.bookImportFileName ?? '',
    );

    try {
      await showDialog(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text('import_file_name'.getString(dialogContext)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'import_file_name_js_hint'.getString(dialogContext),
                  style: const TextStyle(fontSize: 13),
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
              onPressed: () => Navigator.pop(dialogContext),
              child: Text('cancel'.getString(dialogContext)),
            ),
            TextButton(
              onPressed: () {
                AppConfig.instance.bookImportFileName = controller.text;
                Navigator.pop(dialogContext);
              },
              child: Text('confirm'.getString(dialogContext)),
            ),
          ],
        ),
      );
    } finally {
      controller.dispose();
    }
  }

  /// 导入单个文件
  ///
  /// 对齐原项目 LocalBook.importFile：先复制到内部存储，再调用统一导入入口
  /// 书名/作者解析、Book 字段填充、DB 插入、upBookInfo（封面/简介/字数）等
  /// 全部委托给 LocalBookUtils.importFile，避免重复实现导致逻辑分叉。
  Future<void> _importFile(String filePath) async {
    final fileName = path.basenameWithoutExtension(filePath);
    final extension = path.extension(filePath).toLowerCase();

    // 1. 将文件复制到应用内部存储（应用只操作内部数据，不依赖外部路径）
    final internalDir = await _getInternalBooksDir();
    final internalPath = path.join(internalDir.path, '$fileName$extension');
    int index = 1;
    String finalInternalPath = internalPath;
    while (await File(finalInternalPath).exists()) {
      finalInternalPath = path.join(
        internalDir.path,
        '$fileName($index)$extension',
      );
      index++;
    }
    await File(filePath).copy(finalInternalPath);

    // 2. 委托 LocalBookUtils.importFile 完成解析与入库
    //    对应原项目 LocalBook.importFile(uri)：分析书名作者、创建 Book、
    //    upBookInfo、insertBook
    //    注意：禁止在此处重复实现 _analyzeNameAuthor，所有解析逻辑应统一
    //    走 LocalBookUtils._analyzeNameAuthor（对齐原项目 nameAuthorPatterns
    //    + AppPattern.nameRegex/authorRegex + 用户脚本）
    await LocalBookUtils.importFile(finalInternalPath);
  }

  /// 获取内部存储的书籍存放目录
  ///
  /// 桌面平台（Windows/macOS）：使用可执行文件所在目录下的 book 子目录
  /// （对应原项目 Android 默认保存到应用内部存储，桌面端对齐 app_database.dart
  /// 的路径策略，统一存放于安装目录下的 data/db 同级 book/ 目录）
  /// 移动平台：使用应用文档目录下的 book 子目录
  Future<Directory> _getInternalBooksDir() async {
    Directory booksDir;
    if (Platform.isWindows || Platform.isMacOS) {
      // 桌面平台：使用可执行文件所在目录下的 book 子目录
      final executablePath = Platform.resolvedExecutable;
      booksDir = Directory(path.join(path.dirname(executablePath), 'book'));
    } else {
      // 移动平台：使用应用文档目录下的 book 子目录
      final docsDir = await getApplicationDocumentsDirectory();
      booksDir = Directory(path.join(docsDir.path, 'book'));
    }
    if (!await booksDir.exists()) {
      await booksDir.create(recursive: true);
    }
    return booksDir;
  }
}

/// 内部文件选择器回调（对齐原项目 FilePickerCallbackImpl）
class _FilePickerCallback implements FilePickerCallback {
  final void Function(String?) _callback;

  _FilePickerCallback(this._callback);

  @override
  void onResult(String? path) => _callback(path);
}
