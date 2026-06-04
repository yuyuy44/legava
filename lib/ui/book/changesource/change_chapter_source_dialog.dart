import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/search_book.dart';
import 'package:legado_flutter/helpers/config/app_config.dart'; // AppConfig
import 'package:legado_flutter/helpers/config/source_config.dart'; // SourceConfig
import 'package:legado_flutter/ui/book/source/edit/book_source_edit_activity.dart';
import 'change_chapter_source_view_model.dart';
import 'change_source_adapter.dart';

/// 章节换源对话框 - 对应原 Android 项目的 ChangeChapterSourceDialog
class ChangeChapterSourceDialog extends ConsumerStatefulWidget {
  final String bookUrl;
  final int chapterIndex;
  final String chapterTitle;
  final Function(String content)?
  onContentReplaced; // 对应原项目 CallBack.replaceContent

  const ChangeChapterSourceDialog({
    super.key,
    required this.bookUrl,
    required this.chapterIndex,
    required this.chapterTitle,
    this.onContentReplaced,
  });

  @override
  ConsumerState<ChangeChapterSourceDialog> createState() =>
      _ChangeChapterSourceDialogState();
}

class _ChangeChapterSourceDialogState
    extends ConsumerState<ChangeChapterSourceDialog> {
  @override
  void initState() {
    super.initState();

    // 初始化
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref
          .read(changeChapterSourceProvider.notifier)
          .initChapter(widget.bookUrl, widget.chapterIndex);
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(changeChapterSourceProvider);

    return AlertDialog(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('章节换源'),
                    const SizedBox(height: 4),
                    Text(
                      widget.chapterTitle,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              // 菜单按钮（对应原项目 toolBar menu）
              PopupMenuButton<String>(
                onSelected: (value) => _handleMenuAction(value),
                itemBuilder: (context) => [
                  CheckedPopupMenuItem(
                    value: 'check_author',
                    checked: AppConfig().changeSourceCheckAuthor,
                    child: const Text('检查作者'),
                  ),
                  CheckedPopupMenuItem(
                    value: 'load_word_count',
                    checked: AppConfig().changeSourceLoadWordCount,
                    child: const Text('加载字数'),
                  ),
                  CheckedPopupMenuItem(
                    value: 'load_info',
                    checked: AppConfig().changeSourceLoadInfo,
                    child: const Text('加载详情'),
                  ),
                  CheckedPopupMenuItem(
                    value: 'load_toc',
                    checked: AppConfig().changeSourceLoadToc,
                    child: const Text('加载目录'),
                  ),
                  const PopupMenuDivider(),
                  const PopupMenuItem(
                    value: 'source_manage',
                    child: Text('书源管理'),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      content: SizedBox(
        width: double.maxFinite,
        height: 400,
        child: state.isLoading && state.searchResults.isEmpty
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 16),
                  Text(state.progressText),
                  if (state.progress > 0)
                    LinearProgressIndicator(value: state.progress / 100),
                ],
              )
            : state.error != null
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('错误: ${state.error}'),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () {
                      ref
                          .read(changeChapterSourceProvider.notifier)
                          .retrySearch();
                    },
                    child: const Text('重试'),
                  ),
                ],
              )
            : ListView.builder(
                itemCount: state.searchResults.length,
                itemBuilder: (context, index) {
                  final searchBook = state.searchResults[index];
                  final isChecked = searchBook.bookUrl == state.book?.bookUrl;
                  final bookScore = SourceConfig.getBookScore(
                    searchBook.origin,
                    searchBook.name,
                    searchBook.author,
                  );

                  return ChangeSourceAdapter(
                    searchBook: searchBook,
                    isChecked: isChecked,
                    bookScore: bookScore,
                    onTap: () {
                      _onSelectSource(searchBook);
                    },
                    onLongPress: () => _showLongPressMenu(searchBook),
                    onViewSource: () {
                      Navigator.pop(context);
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (context) => BookSourceEditActivity(
                            bookSourceUrl: searchBook.origin,
                          ),
                        ),
                      );
                    },
                    onEditSource: () {
                      Navigator.pop(context);
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (context) => BookSourceEditActivity(
                            bookSourceUrl: searchBook.origin,
                          ),
                        ),
                      );
                    },
                    onTopSource: () {
                      // 置顶
                      ref.read(changeChapterSourceProvider.notifier).topSource(searchBook);
                    },
                    onBottomSource: () {
                      // 置底
                      ref.read(changeChapterSourceProvider.notifier).bottomSource(searchBook);
                    },
                    onSetScore: (score) {
                      SourceConfig.setBookScore(
                        searchBook.origin,
                        searchBook.name,
                        searchBook.author,
                        score,
                      );
                      setState(() {});
                    },
                  );
                },
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
      ],
    );
  }

  /// 处理菜单操作（对应原项目 onMenuItemClick）
  void _handleMenuAction(String action) {
    switch (action) {
      case 'check_author':
        AppConfig().changeSourceCheckAuthor = !AppConfig().changeSourceCheckAuthor;
        ref.read(changeChapterSourceProvider.notifier).retrySearch();
        break;
      case 'load_word_count':
        AppConfig().changeSourceLoadWordCount = !AppConfig().changeSourceLoadWordCount;
        break;
      case 'load_info':
        AppConfig().changeSourceLoadInfo = !AppConfig().changeSourceLoadInfo;
        break;
      case 'load_toc':
        AppConfig().changeSourceLoadToc = !AppConfig().changeSourceLoadToc;
        break;
      case 'source_manage':
        Navigator.of(context).pushNamed('/book/source/manage');
        break;
    }
  }

  /// 长按菜单（对应原项目 ChangeChapterSourceAdapter 长按菜单）
  void _showLongPressMenu(SearchBook searchBook) {
    final bookScore = SourceConfig.getBookScore(
      searchBook.origin,
      searchBook.name,
      searchBook.author,
    );

    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.arrow_upward),
              title: const Text('置顶'),
              onTap: () {
                Navigator.pop(context);
                ref.read(changeChapterSourceProvider.notifier).topSource(searchBook);
              },
            ),
            ListTile(
              leading: const Icon(Icons.arrow_downward),
              title: const Text('置底'),
              onTap: () {
                Navigator.pop(context);
                ref.read(changeChapterSourceProvider.notifier).bottomSource(searchBook);
              },
            ),
            const Divider(),
            ListTile(
              leading: Icon(
                Icons.thumb_up,
                color: bookScore > 0 ? Colors.red : null,
              ),
              title: const Text('好评'),
              onTap: () {
                Navigator.pop(context);
                SourceConfig.setBookScore(
                  searchBook.origin,
                  searchBook.name,
                  searchBook.author,
                  1,
                );
                setState(() {});
              },
            ),
            ListTile(
              leading: Icon(
                Icons.thumb_down,
                color: bookScore < 0 ? Colors.blue : null,
              ),
              title: const Text('差评'),
              onTap: () {
                Navigator.pop(context);
                SourceConfig.setBookScore(
                  searchBook.origin,
                  searchBook.name,
                  searchBook.author,
                  -1,
                );
                setState(() {});
              },
            ),
            if (bookScore != 0)
              ListTile(
                leading: const Icon(Icons.remove_circle_outline),
                title: const Text('取消评分'),
                onTap: () {
                  Navigator.pop(context);
                  SourceConfig.setBookScore(
                    searchBook.origin,
                    searchBook.name,
                    searchBook.author,
                    0,
                  );
                  setState(() {});
                },
              ),
          ],
        ),
      ),
    );
  }

  /// 选择书源并获取内容
  Future<void> _onSelectSource(SearchBook searchBook) async {
    // 使用 ref.read() 获取当前状态
    final currentState = ref.read(changeChapterSourceProvider);
    final book = currentState.book;
    final chapter = currentState.currentChapter;
    final notifier = ref.read(changeChapterSourceProvider.notifier);

    if (book == null || chapter == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('书籍或章节不存在')));
      return;
    }

    // 显示加载对话框
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const AlertDialog(
        content: Row(
          children: [
            CircularProgressIndicator(),
            SizedBox(width: 16),
            Text('正在获取章节内容...'),
          ],
        ),
      ),
    );

    try {
      // 获取下一章节的 URL
      final nextChapterUrl = await _getNextChapterUrl(
        book.bookUrl,
        chapter.index,
      );

      // 获取新章节内容
      final content = await notifier.getContent(book, chapter, nextChapterUrl);

      if (!mounted) return;
      Navigator.pop(context); // 关闭加载对话框

      if (content != null && content.isNotEmpty) {
        // 替换内容
        await notifier.replaceContent(content);

        if (!mounted) return;
        Navigator.pop(context); // 关闭换源对话框

        // 通知阅读器更新内容（对应原项目 Line 85: callBack?.replaceContent(it)）
        widget.onContentReplaced?.call(content);

        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('换源成功')));
      } else {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('获取内容失败')));
      }
    } catch (e) {
      if (!mounted) return;
      Navigator.pop(context); // 关闭加载对话框

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('换源失败: $e')));
    }
  }

  /// 获取下一章节的 URL
  Future<String?> _getNextChapterUrl(String bookUrl, int currentIndex) async {
    try {
      // 从数据库获取所有章节
      final chapters = await appDb.bookChapterDao.getChapterList(bookUrl);

      // 找到下一章节
      if (currentIndex + 1 < chapters.length) {
        return chapters[currentIndex + 1].url;
      }
      return null;
    } catch (e) {
      print('ChangeChapterSource: 获取下一章失败');
      return null;
    }
  }
}
