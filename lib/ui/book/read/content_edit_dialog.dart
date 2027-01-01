import 'package:legava/generated/i18n_keys.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart'; // Clipboard
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/view_models/read_book.dart'; // ReadBook, readBookProvider
import 'package:legava/utils/color_utils.dart';
import 'package:legava/helpers/book/book_help.dart'; // BookHelp
import 'package:legava/helpers/book/content_processor.dart'; // ContentProcessor
import 'package:legava/helpers/book/content_edit_projection.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/data/app_database.dart'; // appDb
import 'package:legava/data/entities/book_chapter.dart'; // BookChapter
import 'package:legava/view_models/web_book.dart'; // WebBook
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/utils/app_toast.dart';

/// 内容编辑对话框 - 的 ContentEditDialog.kt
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

  /// 纯文本编辑：隐藏图片标记，保存时再放回
  bool _plainText = false;
  ContentEditProjection? _projection;

  @override
  void initState() {
    super.initState();
    _contentController = TextEditingController();
    _titleController = TextEditingController();
    _scrollController = ScrollController(); // 初始化 ScrollController
    _plainText = AppConfig.instance.contentEditPlainText;
    unawaited(_loadContent());
  }

  @override
  void dispose() {
    _contentController.dispose();
    _titleController.dispose();
    _scrollController.dispose(); // 释放 ScrollController
    _searchController.dispose();
    super.dispose();
  }

  // ==================== 内容搜索（对应内容编辑搜索：正则/大小写/循环定位/匹配计数） ====================

  /// 搜索栏可见性
  bool _searchVisible = false;

  /// 搜索词
  final TextEditingController _searchController = TextEditingController();

  /// 是否区分大小写
  bool _searchCaseSensitive = false;

  /// 是否使用正则
  bool _searchRegex = false;

  /// 当前高亮的匹配序号（1 基，0 表示无匹配）
  int _searchCurrent = 0;

  /// 匹配总数
  int _searchTotal = 0;

  /// 计算内容中所有匹配（对应匹配计数）
  ///
  /// 正则写错时返回空列表而不是崩溃（对应对 FormatException 的兜底）。
  List<RegExpMatch> _findMatches(String content) {
    final query = _searchController.text;
    if (query.isEmpty) {
      _searchCurrent = 0;
      _searchTotal = 0;
      return const [];
    }
    try {
      final pattern = _searchRegex
          ? RegExp(query, caseSensitive: _searchCaseSensitive)
          : RegExp(RegExp.escape(query), caseSensitive: _searchCaseSensitive);
      final matches = pattern.allMatches(content).toList();
      _searchTotal = matches.length;
      if (_searchCurrent < 1 || _searchCurrent > matches.length) {
        _searchCurrent = matches.isEmpty ? 0 : 1;
      }
      return matches;
    } on FormatException {
      _searchTotal = 0;
      _searchCurrent = 0;
      return const [];
    }
  }

  /// 定位到指定匹配（循环定位，对应循环查找）
  void _goToMatch(int target) {
    final content = _contentController.text;
    final matches = _findMatches(content);
    if (matches.isEmpty) return;
    // 循环：越过末尾回到开头，越过开头回到末尾
    final count = matches.length;
    var index = (target - 1) % count;
    if (index < 0) index += count;
    _searchCurrent = index + 1;
    final match = matches[index];
    _contentController.selection = TextSelection(
      baseOffset: match.start,
      extentOffset: match.end,
    );
    // 滚动到匹配位置（按字符偏移估算行号）
    final textBefore = content.substring(0, match.start);
    final lineIndex = '\n'.allMatches(textBefore).length;
    const lineHeight = 24.0; // 与 TextField 默认行高接近的估算值
    final targetOffset = lineIndex * lineHeight - 100;
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        targetOffset.clamp(0.0, _scrollController.position.maxScrollExtent),
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    }
    setState(() {});
  }

  /// 下一个匹配
  void _nextMatch() => _goToMatch(_searchCurrent + 1);

  /// 上一个匹配
  void _prevMatch() => _goToMatch(_searchCurrent - 1);

  /// 搜索词变化时重算匹配
  void _onSearchChanged() {
    setState(() {
      _searchCurrent = 0;
      _searchTotal = 0;
    });
  }

  /// 切换搜索栏
  void _toggleSearch() {
    setState(() {
      _searchVisible = !_searchVisible;
      if (!_searchVisible) {
        _searchController.clear();
        _searchCurrent = 0;
        _searchTotal = 0;
      }
    });
  }

  /// 加载章节内容（ContentEditViewModel.initContent Line 139-166）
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
              await WebBook.getContentAwait(bookSource, book, chapter);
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
        final raw = _originalContent ?? '';
        _projection = _plainText ? ContentEditProjection(raw) : null;
        _contentController.text = _projection?.text ?? raw;

        // 滚动到当前位置（Line 70-75）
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

  /// 滚动到当前位置（Line 70-75）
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

    // 纯文本模式下 durChapterPos 是原文坐标，需映射到显示坐标
    final charIndex =
        (_projection?.displayOffset(durChapterPos) ?? durChapterPos).clamp(
          0,
          content.length,
        );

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

  /// 保存内容（save Line 123-133）
  Future<void> _save() async {
    final edited = _contentController.text;
    if (edited.isEmpty) return;
    // 纯文本模式：把编辑结果写回投影，放回区间内的图片标记
    final projection = _projection;
    final content = projection != null
        ? projection.replace(0, projection.text.length, edited)
        : edited;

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
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(AppI18n.t('save_success'))));
      }
    } catch (e) {
      debugPrint('ContentEditDialog - 保存失败: $e');
      if (mounted) {
        AppToast.showMessage(I18nFmt.saveFailed(e));
      }
    }
  }

  /// 编辑标题（editTitle Line 99-116）
  Future<void> _editTitle() async {
    final chapter = _currentChapter;
    if (chapter == null) return;

    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('edit_title'.getString(context)),
        content: TextField(
          controller: _titleController,
          decoration: InputDecoration(
            labelText: 'chapter_title'.getString(context),
          ),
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
          AppToast.showMessage(I18nFmt.updateTitleFailedArg(e));
        }
      }
    }
  }

  /// 切换纯文本编辑：先把当前编辑内容还原成带标记的原文，再按新模式投影
  void _togglePlainText() {
    final edited = _contentController.text;
    final old = _projection;
    final raw = old != null ? old.replace(0, old.text.length, edited) : edited;
    setState(() {
      _plainText = !_plainText;
      AppConfig.instance.contentEditPlainText = _plainText;
      _projection = _plainText ? ContentEditProjection(raw) : null;
      _contentController.text = _projection?.text ?? raw;
      _originalContent = raw;
    });
  }

  /// 复制全部内容
  void _copyAll() {
    final title = _titleController.text;
    final content = _contentController.text;
    final fullText = '$title\n$content';

    unawaited(Clipboard.setData(ClipboardData(text: fullText)));

    if (mounted) {
      AppToast.showMessage('copied_to_clipboard'.getString(context));
    }
  }

  @override
  Widget build(BuildContext context) {
    // setLayout(1f, MATCH_PARENT) - 全屏对话框
    return Dialog(
      alignment: Alignment.center,
      insetPadding: EdgeInsets.zero,
      child: SizedBox(
        width: MediaQuery.sizeOf(context).width,
        height: MediaQuery.sizeOf(context).height,
        child: Column(
          children: [
            // 工具栏（toolBar）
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
                  // 保存按钮（menu_save showAsAction="always"，常驻显示在 Toolbar）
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
                        case 'plain_text':
                          _togglePlainText();
                          break;
                      }
                    },
                    itemBuilder: (context) => [
                      PopupMenuItem(
                        value: 'reset',
                        child: Row(
                          children: [
                            Icon(
                              Icons.refresh,
                              color: ColorUtils.popupMenuForeground(
                                Theme.of(context),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text('reset'.getString(context)),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'copy',
                        child: Row(
                          children: [
                            Icon(
                              Icons.copy,
                              color: ColorUtils.popupMenuForeground(
                                Theme.of(context),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text('copy_all'.getString(context)),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'plain_text',
                        child: Row(
                          children: [
                            Icon(
                              _plainText
                                  ? Icons.check_box
                                  : Icons.check_box_outline_blank,
                              color: ColorUtils.popupMenuForeground(
                                Theme.of(context),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text('content_edit_plain_text'.getString(context)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  // 搜索按钮（对应内容编辑的搜索入口）
                  IconButton(
                    icon: Icon(
                      Icons.search,
                      color: Theme.of(context).colorScheme.onPrimary,
                    ),
                    tooltip: 'search'.getString(context),
                    onPressed: _toggleSearch,
                  ),
                ],
              ),
            ),

            // 搜索栏（对应内容编辑搜索：正则/大小写/循环定位/匹配计数）
            if (_searchVisible)
              Material(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          autofocus: true,
                          onChanged: (_) => _onSearchChanged(),
                          decoration: InputDecoration(
                            isDense: true,
                            hintText: 'search'.getString(context),
                            border: const OutlineInputBorder(),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                          ),
                        ),
                      ),
                      // 匹配计数（对应"n/N" 展示）
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Text(
                          _searchTotal > 0
                              ? '$_searchCurrent/$_searchTotal'
                              : '0/0',
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                      ),
                      // 区分大小写（对应搜索选项）
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints.tightFor(
                          width: 32,
                          height: 36,
                        ),
                        icon: const Icon(Icons.text_fields, size: 20),
                        isSelected: _searchCaseSensitive,
                        tooltip: 'case_sensitive'.getString(context),
                        onPressed: () => setState(
                          () => _searchCaseSensitive = !_searchCaseSensitive,
                        ),
                      ),
                      // 正则（对应搜索选项）
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints.tightFor(
                          width: 32,
                          height: 36,
                        ),
                        icon: const Icon(Icons.code, size: 20),
                        isSelected: _searchRegex,
                        tooltip: 'regex'.getString(context),
                        onPressed: () =>
                            setState(() => _searchRegex = !_searchRegex),
                      ),
                      // 上一个
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints.tightFor(
                          width: 32,
                          height: 36,
                        ),
                        icon: const Icon(Icons.keyboard_arrow_up),
                        tooltip: 'previous'.getString(context),
                        onPressed: _searchTotal > 0 ? _prevMatch : null,
                      ),
                      // 下一个
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints.tightFor(
                          width: 32,
                          height: 36,
                        ),
                        icon: const Icon(Icons.keyboard_arrow_down),
                        tooltip: 'next'.getString(context),
                        onPressed: _searchTotal > 0 ? _nextMatch : null,
                      ),
                      // 关闭搜索栏
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints.tightFor(
                          width: 32,
                          height: 36,
                        ),
                        icon: const Icon(Icons.close),
                        tooltip: 'close'.getString(context),
                        onPressed: _toggleSearch,
                      ),
                    ],
                  ),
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
                        hintText: 'edit_chapter_content_hint'.getString(
                          context,
                        ),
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
