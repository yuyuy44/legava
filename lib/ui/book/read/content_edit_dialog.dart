import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // Clipboard
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/view_models/read_book.dart'; // ReadBook, readBookProvider
import 'package:legava/helpers/book/book_help.dart'; // BookHelp
import 'package:legava/helpers/book/content_processor.dart'; // ContentProcessor
import 'package:legava/data/app_database.dart'; // appDb
import 'package:legava/data/entities/book_chapter.dart'; // BookChapter
import 'package:legava/view_models/web_book.dart'; // WebBook
import 'package:legava/utils/app_i18n.dart';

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
    unawaited(_loadContent());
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
        return;
      }

      // 获取当前章节
      final chapter = await appDb.bookChapterDao.getChapterByIndex(
        book.bookUrl,
        readState.durChapterIndex,
      );

      if (chapter == null) {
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
              await WebBook.getContentAwait(
                bookSource,
                book,
                chapter,
                needSave: true, // 自动保存
              );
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
        final contentProcessor = await ContentProcessor.getAsync(book);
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
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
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
    final screenWidth = MediaQuery.sizeOf(context).width;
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
  }

  /// 保存内容（对应原项目 save Line 123-133）
  Future<void> _save() async {
    final content = _contentController.text;
    if (content.isEmpty) return;

    final readState = ref.read(readBookProvider);
    final book = readState.book;
    if (book == null) {
      return;
    }

    final chapter = _currentChapter;
    if (chapter == null) {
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
        ).showSnackBar(SnackBar(content: Text(AppI18n.t('save_success'))));
      }
    } catch (e) {
      debugPrint('ContentEditDialog - 保存失败: $e');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(AppI18n.tFormat('save_failed', [e]))));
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
        title: Text('edit_title'.getString(context)),
        content: TextField(
          controller: _titleController,
          decoration: InputDecoration(labelText: 'chapter_title'.getString(context)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('cancel'.getString(context)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, _titleController.text),
            child: Text('confirm'.getString(context)),
          ),
        ],
      ),
    );

    if (result != null && result.isNotEmpty && mounted) {
      try {
        // 更新章节标题
        chapter.title = result;
        await appDb.bookChapterDao.updateChapter(chapter);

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
          ).showSnackBar(SnackBar(content: Text(AppI18n.tFormat('update_title_failed_arg', [e]))));
        }
      }
    }
  }

  /// 复制全部内容（对应原项目 Line 92-93）
  void _copyAll() {
    final title = _titleController.text;
    final content = _contentController.text;
    final fullText = '$title\n$content';

    unawaited(Clipboard.setData(ClipboardData(text: fullText)));

    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('copied_to_clipboard'.getString(context))));
    }
  }

  @override
  Widget build(BuildContext context) {
    // 对应原项目 setLayout(1f, MATCH_PARENT) - 全屏对话框
    return Dialog(
      alignment: Alignment.center,
      insetPadding: EdgeInsets.zero,
      child: SizedBox(
        width: MediaQuery.sizeOf(context).width,
        height: MediaQuery.sizeOf(context).height,
        child: Column(
          children: [
            // 工具栏（对应原项目 toolBar）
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
                  // 保存按钮（对应原项目 menu_save showAsAction="always"，常驻显示在 Toolbar）
                  IconButton(
                    icon: Icon(
                      Icons.save,
                      color: Theme.of(context).colorScheme.onPrimary,
                    ),
                    tooltip: 'action_save'.getString(context),
                    onPressed: () {
                      unawaited(_save());
                      Navigator.pop(context);
                    },
                  ),
                  // 菜单按钮（重置、复制全部）
                  PopupMenuButton<String>(
                    icon: Icon(
                      Icons.more_vert,
                      color: Theme.of(context).colorScheme.onPrimary,
                    ),
                    onSelected: (value) {
                      switch (value) {
                        case 'reset':
                          unawaited(_loadContent(reset: true));
                          break;
                        case 'copy':
                          _copyAll();
                          break;
                      }
                    },
                    itemBuilder: (context) => [
                      PopupMenuItem(
                        value: 'reset',
                        child: Row(
                          children: [
                            const Icon(Icons.refresh),
                            const SizedBox(width: 8),
                            Text('reset'.getString(context)),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'copy',
                        child: Row(
                          children: [
                            const Icon(Icons.copy),
                            const SizedBox(width: 8),
                            Text('copy_all'.getString(context)),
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
                      decoration: InputDecoration(
                        border: const OutlineInputBorder(),
                        hintText: 'edit_chapter_content_hint'.getString(context),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
