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
  ///
  /// 使用 TextPainter 根据字符偏移量（durChapterPos）计算精确的滚动位置
  void _scrollToCurrentPosition() {
    if (!_scrollController.hasClients) return;
    if (!mounted) return;

    final readState = ref.read(readBookProvider);
    final durChapterPos = readState.durChapterPos;
    final content = _contentController.text;

    // 如果字符位置为 0 或内容为空，不滚动
    if (durChapterPos <= 0 || content.isEmpty) return;

    // 限制字符位置在内容范围内
    final charIndex = durChapterPos.clamp(0, content.length);

    // 使用 TextPainter 计算精确的滚动位置
    final textBeforeCursor = content.substring(0, charIndex);

    // 获取编辑区域的可用宽度
    // 对话框宽度 90% - 外部 Padding 32 - OutlineInputBorder 水平内边距约 24 - 边框宽度约 2
    final screenWidth = MediaQuery.of(context).size.width;
    final availableWidth = screenWidth * 0.9 - 32 - 24 - 2;

    // 使用主题的文本样式（与 TextField 默认样式一致）
    final textStyle = DefaultTextStyle.of(context).style;

    final textPainter = TextPainter(
      text: TextSpan(text: textBeforeCursor, style: textStyle),
      maxLines: null,
      textDirection: TextDirection.ltr,
    );

    textPainter.layout(maxWidth: availableWidth);

    // TextPainter 计算的高度即为文本的精确高度
    // 加上 InputDecoration 的顶部内边距（OutlineInputBorder 约 20px）和顶部边框（约 1px）
    const textFieldTopPadding = 21.0;
    final scrollOffset = textPainter.height + textFieldTopPadding;

    // 确保不超过最大滚动范围
    final maxScroll = _scrollController.position.maxScrollExtent;
    final targetOffset = scrollOffset.clamp(0.0, maxScroll);

    _scrollController.animateTo(
      targetOffset,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );

    debugPrint(
      'ContentEditDialog - 滚动到字符位置 $charIndex，精确偏移: $targetOffset',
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
