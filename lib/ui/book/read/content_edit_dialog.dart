import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // Clipboard
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/models/read_book.dart'; // ReadBook, readBookProvider
import 'package:legado_flutter/helpers/book/book_help.dart'; // BookHelp
import 'package:legado_flutter/helpers/book/content_processor.dart'; // ContentProcessor
import 'package:legado_flutter/data/app_database.dart'; // appDb
import 'package:legado_flutter/data/entities/book_chapter.dart'; // BookChapter
import 'package:legado_flutter/models/web_book/web_book.dart'; // WebBook

/// 内容编辑对话框 - 对应原 Android 项目的 ContentEditDialog.kt
///
/// 主要用于本地书籍的内容修正
class ContentEditDialog extends ConsumerStatefulWidget {
  const ContentEditDialog({super.key});

  @override
  ConsumerState<ContentEditDialog> createState() => _ContentEditDialogState();
}

class _ContentEditDialogState extends ConsumerState<ContentEditDialog> {
  late TextEditingController _contentController;
  late TextEditingController _titleController;
  late ScrollController _scrollController; // 添加 ScrollController
  bool _isLoading = false;
  String? _originalContent;
  BookChapter? _currentChapter;

  @override
  void initState() {
    super.initState();
    _contentController = TextEditingController();
    _titleController = TextEditingController();
    _scrollController = ScrollController(); // 初始化 ScrollController
    _loadContent();
  }

  @override
  void dispose() {
    _contentController.dispose();
    _titleController.dispose();
    _scrollController.dispose(); // 释放 ScrollController
    super.dispose();
  }

  /// 加载章节内容（对应原项目 ContentEditViewModel.initContent Line 139-166）
  Future<void> _loadContent({bool reset = false}) async {
    setState(() {
      _isLoading = true;
    });

    try {
      final readState = ref.read(readBookProvider);
      final book = readState.book;
      if (book == null) {
        debugPrint('ContentEditDialog - 没有打开书籍');
        return;
      }

      // 获取当前章节
      final chapter = await appDb.bookChapterDao.getChapterByIndex(
        book.bookUrl,
        readState.durChapterIndex,
      );

      if (chapter == null) {
        debugPrint('ContentEditDialog - 章节不存在');
        return;
      }

      _currentChapter = chapter;
      _titleController.text = chapter.getDisplayTitle();

      String? content;

      if (reset) {
        // 重置内容：删除缓存并重新加载
        await BookHelp.delContent(book, chapter);

        // 如果不是本地书籍，尝试从网络重新下载
        if (!book.isLocal) {
          try {
            // 获取书源
            final bookSource = await appDb.bookSourceDao.getBookSourceAddBook(
              book.bookUrl,
            );

            if (bookSource != null) {
              // 使用 WebBook.getContentAwait 从网络重新下载内容
              debugPrint('ContentEditDialog - 从网络重新下载章节内容');
              final webContent = await WebBook.getContentAwait(
                bookSource,
                book,
                chapter,
                needSave: true, // 自动保存
              );
              debugPrint(
                'ContentEditDialog - 从网络下载成功，内容长度: ${webContent.length}',
              );
            } else {
              debugPrint('ContentEditDialog - 未找到书源，无法从网络下载');
            }
          } catch (e) {
            debugPrint('ContentEditDialog - 从网络下载失败: $e');
          }
        }
      }

      // 获取内容
      content = await BookHelp.getContent(book, chapter);

      if (content != null) {
        // 使用 ContentProcessor 处理内容（去除标题等）
        final contentProcessor = ContentProcessor.get(book);
        final processedContent = await contentProcessor.getContent(
          book,
          chapter,
          content,
          includeTitle: false,
        );

        _originalContent = processedContent.toString();
        _contentController.text = _originalContent ?? '';

        // 滚动到当前位置（对应原项目 Line 70-75）
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _scrollToCurrentPosition();
        });
      }
    } catch (e) {
      debugPrint('ContentEditDialog - 加载内容失败: $e');
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  /// 滚动到当前位置（对应原项目 Line 70-75）
  void _scrollToCurrentPosition() {
    if (!_scrollController.hasClients) return;

    final readState = ref.read(readBookProvider);
    final durPageIndex = readState.durPageIndex;
    final totalPages = readState.totalPages;

    // 如果总页数为 0 或当前页为 0，不滚动
    if (totalPages <= 0 || durPageIndex <= 0) return;

    // 估算滚动位置：假设每页高度约为屏幕高度的 80%
    // 这是一个近似值，实际效果取决于字体大小和行距
    final screenHeight = MediaQuery.of(context).size.height;
    const pageHeightRatio = 0.8; // 每页约占屏幕高度的 80%
    final estimatedScrollOffset = durPageIndex * screenHeight * pageHeightRatio;

    // 执行滚动
    _scrollController.animateTo(
      estimatedScrollOffset,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );

    debugPrint(
      'ContentEditDialog - 滚动到第 $durPageIndex 页，估算偏移: $estimatedScrollOffset',
    );
  }

  /// 保存内容（对应原项目 save Line 123-133）
  Future<void> _save() async {
    final content = _contentController.text;
    if (content.isEmpty) return;

    final readState = ref.read(readBookProvider);
    final book = readState.book;
    if (book == null) {
      debugPrint('ContentEditDialog - 没有打开书籍');
      return;
    }

    final chapter = _currentChapter;
    if (chapter == null) {
      debugPrint('ContentEditDialog - 章节不存在');
      return;
    }

    try {
      // 保存文本内容
      await BookHelp.saveText(book, chapter, content);

      // 重新加载内容
      final readNotifier = ref.read(readBookProvider.notifier);
      await readNotifier.loadContent(false, () {});

      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('保存成功')));
      }
    } catch (e) {
      debugPrint('ContentEditDialog - 保存失败: $e');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('保存失败: $e')));
      }
    }
  }

  /// 编辑标题（对应原项目 editTitle Line 99-116）
  Future<void> _editTitle() async {
    final chapter = _currentChapter;
    if (chapter == null) return;

    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('编辑标题'),
        content: TextField(
          controller: _titleController,
          decoration: const InputDecoration(labelText: '章节标题'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, _titleController.text),
            child: const Text('确定'),
          ),
        ],
      ),
    );

    if (result != null && result.isNotEmpty && mounted) {
      try {
        // 更新章节标题
        chapter.title = result;
        appDb.bookChapterDao.updateChapter(chapter);

        // 更新标题显示
        setState(() {
          _titleController.text = chapter.getDisplayTitle();
        });

        // 重新加载内容
        final readNotifier = ref.read(readBookProvider.notifier);
        await readNotifier.loadContent(false, () {});
      } catch (e) {
        debugPrint('ContentEditDialog - 更新标题失败: $e');
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('更新标题失败: $e')));
        }
      }
    }
  }

  /// 复制全部内容（对应原项目 Line 92-93）
  void _copyAll() {
    final title = _titleController.text;
    final content = _contentController.text;
    final fullText = '$title\n$content';

    Clipboard.setData(ClipboardData(text: fullText));

    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('已复制到剪贴板')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 工具栏
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary,
            ),
            child: Row(
              children: [
                // 标题（可点击编辑）
                Expanded(
                  child: GestureDetector(
                    onTap: _editTitle,
                    child: Text(
                      _titleController.text,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                // 菜单按钮
                PopupMenuButton<String>(
                  icon: Icon(
                    Icons.more_vert,
                    color: Theme.of(context).colorScheme.onPrimary,
                  ),
                  onSelected: (value) {
                    switch (value) {
                      case 'save':
                        _save();
                        Navigator.pop(context);
                        break;
                      case 'reset':
                        _loadContent(reset: true);
                        break;
                      case 'copy':
                        _copyAll();
                        break;
                    }
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(
                      value: 'save',
                      child: Row(
                        children: [
                          Icon(Icons.save),
                          SizedBox(width: 8),
                          Text('保存'),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'reset',
                      child: Row(
                        children: [
                          Icon(Icons.refresh),
                          SizedBox(width: 8),
                          Text('重置'),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'copy',
                      child: Row(
                        children: [
                          Icon(Icons.copy),
                          SizedBox(width: 8),
                          Text('复制全部'),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // 加载指示器
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.all(16),
              child: CircularProgressIndicator(),
            ),

          // 内容编辑区
          if (!_isLoading)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: SingleChildScrollView(
                  controller: _scrollController,
                  child: TextField(
                    controller: _contentController,
                    maxLines: null,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      hintText: '编辑章节内容...',
                    ),
                  ),
                ),
              ),
            ),

          // 底部按钮
          Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () {
                    _save(); // 取消时也保存
                    Navigator.pop(context);
                  },
                  child: const Text('取消'),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () {
                    _save();
                    Navigator.pop(context);
                  },
                  child: const Text('保存'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
