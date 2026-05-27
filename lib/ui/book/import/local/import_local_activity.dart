import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_selector/file_selector.dart';
import 'package:path/path.dart' as path;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:legado_flutter/data/entities/book.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/book_chapter.dart';
import 'package:legado_flutter/models/local_book/epub_file.dart'; // EpubFile
import 'package:legado_flutter/models/local_book/local_book.dart'; // LocalBookUtils
import 'package:legado_flutter/ui/main/bookshelf/bookshelf_view_model.dart'; // BookshelfViewModel
import 'package:legado_flutter/constants/constants.dart';

/// 本地书籍导入界面 - 使用系统原生文件选择器
/// 适配 iOS、Android 和 Windows 平台
class ImportBookScreen extends ConsumerStatefulWidget {
  const ImportBookScreen({super.key});

  @override
  ConsumerState<ImportBookScreen> createState() => _ImportBookScreenState();
}

class _ImportBookScreenState extends ConsumerState<ImportBookScreen> {
  bool _isImporting = false;
  int _successCount = 0;
  int _failCount = 0;

  // 支持的书籍格式
  final List<String> _supportedExtensions = [
    'txt',
    'epub',
    'pdf',
    'umd',
    'mobi',
    'azw3',
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('导入本地书籍'),
        actions: [
          IconButton(
            icon: const Icon(Icons.help_outline),
            onPressed: _showHelp,
            tooltip: '帮助',
          ),
        ],
      ),
      body: _isImporting ? _buildImportingView() : _buildImportOptions(),
    );
  }

  Widget _buildImportOptions() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 说明卡片
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        '支持的格式',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _supportedExtensions.map((ext) {
                      return Chip(
                        label: Text(ext.toUpperCase()),
                        backgroundColor: Theme.of(
                          context,
                        ).colorScheme.primaryContainer,
                        labelStyle: TextStyle(
                          color: Theme.of(
                            context,
                          ).colorScheme.onPrimaryContainer,
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 24),

          // 选择单个文件
          ElevatedButton.icon(
            onPressed: _pickSingleFile,
            icon: const Icon(Icons.description),
            label: const Text('选择单个文件'),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
          ),

          const SizedBox(height: 16),

          // 选择多个文件
          ElevatedButton.icon(
            onPressed: _pickMultipleFiles,
            icon: const Icon(Icons.library_books),
            label: const Text('选择多个文件'),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
          ),

          const SizedBox(height: 16),

          // 选择文件夹（仅桌面端）
          if (Platform.isWindows || Platform.isMacOS || Platform.isLinux)
            ElevatedButton.icon(
              onPressed: _pickDirectory,
              icon: const Icon(Icons.folder),
              label: const Text('选择文件夹'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),

          const SizedBox(height: 32),

          // 提示信息
          Card(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.lightbulb_outline,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        '提示',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text('• TXT 文件将自动识别章节'),
                  const Text('• EPUB 文件保留原有结构'),
                  const Text('• 大文件可能需要较长时间处理'),
                  const Text('• 导入后可在书架中查看'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImportingView() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 24),
          const Text('正在导入书籍...'),
          const SizedBox(height: 16),
          if (_successCount > 0 || _failCount > 0)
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

  /// 选择单个文件
  Future<void> _pickSingleFile() async {
    try {
      // 定义文件类型过滤器
      final typeGroup = XTypeGroup(
        label: 'Books',
        extensions: _supportedExtensions,
      );

      final file = await openFile(acceptedTypeGroups: [typeGroup]);

      if (file != null) {
        await _importFile(file.path);

        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('导入成功')));
          Navigator.pop(context, true);
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('选择文件失败: $e')));
      }
    }
  }

  /// 选择多个文件
  Future<void> _pickMultipleFiles() async {
    try {
      // 定义文件类型过滤器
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
        });

        for (final file in files) {
          try {
            await _importFile(file.path);
            _successCount++;
          } catch (e) {
            _failCount++;
          }
        }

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
      if (mounted) {
        setState(() => _isImporting = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('选择文件失败: $e')));
      }
    }
  }

  /// 选择文件夹（仅桌面端）
  Future<void> _pickDirectory() async {
    try {
      final directoryPath = await getDirectoryPath();

      if (directoryPath != null) {
        setState(() {
          _isImporting = true;
          _successCount = 0;
          _failCount = 0;
        });

        final dir = Directory(directoryPath);
        final files = dir.listSync().whereType<File>().where((file) {
          final ext = path.extension(file.path).toLowerCase().substring(1);
          return _supportedExtensions.contains(ext);
        }).toList();

        for (final file in files) {
          try {
            await _importFile(file.path);
            _successCount++;
          } catch (e) {
            _failCount++;
          }
        }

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
      if (mounted) {
        setState(() => _isImporting = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('选择文件夹失败: $e')));
      }
    }
  }

  /// 导入单个文件
  Future<void> _importFile(String filePath) async {
    final fileName = path.basenameWithoutExtension(filePath);
    final extension = path.extension(filePath).toLowerCase();

    // 0. 将文件复制到应用内部存储（应用只操作内部数据，不依赖外部路径）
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
      chapters = await LocalBookUtils.getChapterList(tempBook);
    } catch (e) {
      print('ImportLocal: 解析章节列表失败: $e');
    }

    // 2. 尝试解析文件元数据获取作者
    String author = '未知作者';
    try {
      if (extension == '.epub') {
        await EpubFile.parseUpBookInfo(tempBook);
        if (tempBook.author.isNotEmpty && tempBook.author != '未知作者') {
          author = tempBook.author;
        }
      }
    } catch (e) {
      print('ImportLocal: 解析文件元数据失败');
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

    // 4. 先保存书籍到数据库
    await ref.read(bookshelfProvider.notifier).addBook(book);

    // 5. 保存章节到数据库
    if (chapters.isNotEmpty) {
      for (final chapter in chapters) {
        chapter.bookUrl = finalInternalPath;
      }
      await appDb.bookChapterDao.insertChapter(chaptersList: chapters);
      final savedBook = await appDb.bookDao.getBook(finalInternalPath);
      if (savedBook != null && savedBook.totalChapterNum != chapters.length) {
        savedBook.totalChapterNum = chapters.length;
        await appDb.bookDao.updateBook(book: savedBook);
      }
    }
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
        return BookType.text; // epub也是文本类型
      case '.pdf':
        return BookType.image; // pdf可能包含图片
      case '.mobi':
      case '.azw':
      case '.azw3':
        return BookType.text; // mobi是文本类型
      case '.umd':
        return BookType.text; // umd是文本类型
      default:
        return BookType.text;
    }
  }

  /// 显示帮助信息
  void _showHelp() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('导入帮助'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '如何选择文件：',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              if (Platform.isWindows) const Text('• Windows: 打开文件资源管理器选择文件'),
              if (Platform.isMacOS) const Text('• macOS: 打开 Finder 选择文件'),
              if (Platform.isLinux) const Text('• Linux: 打开文件管理器选择文件'),
              if (Platform.isAndroid) const Text('• Android: 使用文件选择器浏览存储'),
              if (Platform.isIOS) const Text('• iOS: 从"文件"应用选择'),
              const SizedBox(height: 16),
              const Text(
                '支持的格式：',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              ..._supportedExtensions.map(
                (ext) => Text('• ${ext.toUpperCase()}'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('知道了'),
          ),
        ],
      ),
    );
  }
}
