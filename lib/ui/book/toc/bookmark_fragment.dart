import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:super_sliver_list/super_sliver_list.dart';

import 'toc_view_model.dart';
import 'toc_activity_result.dart';
import 'bookmark_adapter.dart';

import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/bookmark.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:flutter_localization/flutter_localization.dart';

/// 书签片段 - 对应原 Android 项目的 BookmarkFragment.kt
class BookmarkFragment extends ConsumerStatefulWidget {
  final int durChapterIndex;

  /// 目录 provider 已改为 family，需携带书籍地址才能取到对应实例
  final String bookUrl;

  const BookmarkFragment({
    super.key,
    required this.durChapterIndex,
    required this.bookUrl,
  });

  @override
  ConsumerState<BookmarkFragment> createState() => _BookmarkFragmentState();
}

class _BookmarkFragmentState extends ConsumerState<BookmarkFragment> {
  final _scrollController = ScrollController();

  /// 按序号定位用（对应原项目 mLayoutManager.scrollToPositionWithOffset）
  final _listController = ListController();

  String? _searchKey; // 搜索关键词

  @override
  void initState() {
    super.initState();
    // 初始加载书签列表
    unawaited(_loadBookmarks());
  }

  @override
  void dispose() {
    _listController.dispose(); // ListController 继承 ChangeNotifier，需释放
    _scrollController.dispose();
    super.dispose();
  }

  /// 加载书签列表（对应原项目 upBookmark Line 57-79）
  Future<void> _loadBookmarks() async {
    final state = ref.read(tocProvider(widget.bookUrl));
    final book = state.book;
    if (book == null) return;

    try {
      List<Bookmark> bookmarks;
      if (_searchKey == null || _searchKey!.isEmpty) {
        // 获取所有书签
        bookmarks = await appDb.bookmarkDao.getByBook(book.name, book.author);
      } else {
        // 搜索书签
        bookmarks = await appDb.bookmarkDao.search(
          book.name,
          book.author,
          _searchKey!,
        );
      }

      if (!mounted) return;

      // 更新 ViewModel 中的书签列表
      ref
          .read(tocProvider(widget.bookUrl).notifier)
          .updateBookmarkList(bookmarks);

      // 滚动到当前章节附近的书签（对应原项目 Line 67-76）
      _scrollToCurrentChapter(bookmarks);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppI18n.tFormat('load_bookmark_failed_arg', [e])),
        ),
      );
    }
  }

  /// 滚动到当前章节附近的书签
  void _scrollToCurrentChapter(List<Bookmark> bookmarks) {
    if (bookmarks.isEmpty) return;

    int scrollPos = 0;
    for (int i = 0; i < bookmarks.length; i++) {
      if (bookmarks[i].chapterIndex >= widget.durChapterIndex) {
        break;
      }
      scrollPos = i;
    }

    // 延迟定位，确保列表已渲染
    // 对齐原项目：mLayoutManager.scrollToPositionWithOffset(scrollPos, 0)
    // —— 瞬时、按序号定位。原实现用 `scrollPos * 80.0` 估算像素并加 300ms
    // 动画，既不准确也不符合原项目。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients && scrollPos < bookmarks.length) {
        _listController.jumpToItem(
          index: scrollPos,
          scrollController: _scrollController,
          alignment: 0.0,
        );
      }
    });
  }

  /// 显示搜索对话框
  Future<void> _showSearchDialog() async {
    final controller = TextEditingController(text: _searchKey);

    try {
      final searchKey = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('search_bookmark'.getString(context)),
          content: TextField(
            controller: controller,
            decoration: InputDecoration(
              hintText: 'input_search_keyword'.getString(context),
              border: const OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('cancel'.getString(context)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, controller.text),
              child: Text('action_search'.getString(context)),
            ),
          ],
        ),
      );

      if (searchKey != null && mounted) {
        setState(() {
          _searchKey = searchKey.isEmpty ? null : searchKey;
        });
        await _loadBookmarks();
      }
    } finally {
      controller.dispose();
    }
  }

  /// 显示编辑/删除对话框（对应原项目 BookmarkDialog Line 20-79）
  Future<void> _showEditDialog(Bookmark bookmark) async {
    final bookTextController = TextEditingController(text: bookmark.bookText);
    final contentController = TextEditingController(text: bookmark.content);

    try {
      await showDialog(
        context: context,
        builder: (context) => Dialog(
          child: SizedBox(
            width: double.maxFinite,
            height: MediaQuery.of(context).size.height * 0.8,
            child: Column(
              children: [
                // 标题栏
                AppBar(
                  title: Text('edit_bookmark'.getString(context)),
                  automaticallyImplyLeading: false,
                  actions: [
                    IconButton(
                      icon: const Icon(Icons.save),
                      onPressed: () async {
                        // 保存书签
                        final updatedBookmark = bookmark.copyWith(
                          bookText: bookTextController.text,
                          content: contentController.text,
                        );

                        try {
                          await appDb.bookmarkDao.updateBookmark(
                            updatedBookmark,
                          );
                          if (!context.mounted) return;
                          Navigator.pop(context);
                          // 重新加载列表
                          await _loadBookmarks();
                        } catch (e) {
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                AppI18n.tFormat('save_failed', [e]),
                              ),
                            ),
                          );
                        }
                      },
                    ),
                  ],
                ),
                // 表单内容
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 章节名称（只读）
                        Text(
                          bookmark.chapterName,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 16),
                        // 书签文本
                        TextField(
                          controller: bookTextController,
                          decoration: InputDecoration(
                            labelText: 'bookmark_text'.getString(context),
                            border: const OutlineInputBorder(),
                          ),
                          maxLines: 3,
                        ),
                        const SizedBox(height: 16),
                        // 书签内容
                        TextField(
                          controller: contentController,
                          decoration: InputDecoration(
                            labelText: 'bookmark_content'.getString(context),
                            border: const OutlineInputBorder(),
                          ),
                          maxLines: 5,
                        ),
                      ],
                    ),
                  ),
                ),
                // 底部按钮
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // 删除按钮
                      ElevatedButton.icon(
                        onPressed: () async {
                          try {
                            await appDb.bookmarkDao.deleteBookmark(
                              bookmark: bookmark,
                            );
                            if (!context.mounted) return;
                            Navigator.pop(context);
                            // 重新加载列表
                            await _loadBookmarks();
                          } catch (e) {
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  AppI18n.tFormat('delete_failed', [e]),
                                ),
                              ),
                            );
                          }
                        },
                        icon: const Icon(Icons.delete),
                        label: Text('action_del'.getString(context)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                          foregroundColor: Colors.white,
                        ),
                      ),
                      // 取消按钮
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text('cancel'.getString(context)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    } finally {
      bookTextController.dispose();
      contentController.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    // 仅订阅 bookmarkList 字段，避免 currentChapterIndex/displayTitleMap 等变化导致书签列表重建
    final bookmarks = ref.watch(
      tocProvider(widget.bookUrl).select((s) => s.bookmarkList),
    );

    if (bookmarks.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.bookmark_border, size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            Text(
              'no_bookmark'.getString(context),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            // 搜索按钮
            TextButton.icon(
              onPressed: _showSearchDialog,
              icon: const Icon(Icons.search),
              label: Text('search_bookmark'.getString(context)),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        // 搜索栏
        Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  decoration: InputDecoration(
                    hintText: 'search_bookmark'.getString(context),
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchKey != null
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              setState(() {
                                _searchKey = null;
                              });
                              unawaited(_loadBookmarks());
                            },
                          )
                        : null,
                    border: const OutlineInputBorder(),
                  ),
                  onChanged: (value) {
                    setState(() {
                      _searchKey = value.isEmpty ? null : value;
                    });
                    unawaited(_loadBookmarks());
                  },
                ),
              ),
            ],
          ),
        ),
        // 书签列表
        Expanded(
          child: SuperListView.builder(
            listController: _listController,
            controller: _scrollController,
            itemCount: bookmarks.length,
            itemBuilder: (context, index) {
              final bookmark = bookmarks[index];
              return BookmarkAdapter(
                bookmark: bookmark,
                onTap: () {
                  // 跳转到书签位置（对应原项目 onClick Line 82-90）
                  //
                  // 必须返回 TocActivityResult：目录页路由是
                  // MaterialPageRoute<TocActivityResult>，返回裸 Map 会抛类型错误
                  Navigator.pop(
                    context,
                    TocActivityResult(
                      index: bookmark.chapterIndex,
                      chapterPos: bookmark.chapterPos,
                      chapterChanged:
                          bookmark.chapterIndex != widget.durChapterIndex,
                    ),
                  );
                },
                onLongPress: () {
                  // 显示编辑/删除菜单（对应原项目 onLongClick Line 92-94）
                  unawaited(_showEditDialog(bookmark));
                },
              );
            },
          ),
        ),
      ],
    );
  }
}
