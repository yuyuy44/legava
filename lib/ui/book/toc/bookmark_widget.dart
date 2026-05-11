import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'toc_view_model.dart';
import 'bookmark_adapter.dart';

/// 书签组件 - 对应原 Android 项目的 BookmarkFragment.kt
///
/// TODO: 需要实现完整的书签列表功能（搜索、滚动定位等）
class BookmarkWidget extends ConsumerStatefulWidget {
  final int durChapterIndex;

  const BookmarkWidget({super.key, required this.durChapterIndex});

  @override
  ConsumerState<BookmarkWidget> createState() => _BookmarkWidgetState();
}

class _BookmarkWidgetState extends ConsumerState<BookmarkWidget> {
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(tocViewModelProvider);

    // TODO: 需要从数据库获取书签列表
    final bookmarks = <dynamic>[]; // 占位符

    if (bookmarks.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.bookmark_border, size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            Text('暂无书签', style: Theme.of(context).textTheme.titleMedium),
          ],
        ),
      );
    }

    return ListView.builder(
      controller: _scrollController,
      itemCount: bookmarks.length,
      itemBuilder: (context, index) {
        final bookmark = bookmarks[index];
        return BookmarkAdapter(
          bookmark: bookmark,
          onTap: () {
            // TODO: 跳转到书签位置
          },
          onLongPress: () {
            // TODO: 显示编辑/删除菜单
          },
        );
      },
    );
  }
}
