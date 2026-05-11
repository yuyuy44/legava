import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart'; // 路由导航
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/search_book.dart';
import 'package:legado_flutter/constants/app_log.dart';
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
          Text('章节换源'),
          const SizedBox(height: 4),
          Text(
            widget.chapterTitle,
            style: Theme.of(context).textTheme.bodySmall,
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
                  // 简化版：暂时返回 0，后续可集成书源评分系统
                  final bookScore = 0;

                  return ChangeSourceAdapter(
                    searchBook: searchBook,
                    isChecked: isChecked,
                    bookScore: bookScore,
                    onTap: () {
                      _onSelectSource(searchBook);
                    },
                    onViewSource: () {
                      // 查看书源详情（跳转到书源编辑页）
                      Navigator.pop(context);
                      // 对应原项目 Line 336-340: editSourceResult.launch
                      context.push(
                        '/book/source/edit',
                        extra: {'sourceUrl': searchBook.origin},
                      );
                    },
                    onEditSource: () {
                      // 编辑书源（跳转到书源编辑页）
                      Navigator.pop(context);
                      // 对应原项目 Line 336-340: editSourceResult.launch
                      context.push(
                        '/book/source/edit',
                        extra: {'sourceUrl': searchBook.origin},
                      );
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
      AppLog().put('ChangeChapterSource: 获取下一章失败', error: e);
      return null;
    }
  }
}
