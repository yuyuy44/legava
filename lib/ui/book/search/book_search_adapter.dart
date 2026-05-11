import 'package:flutter/material.dart';
import 'package:legado_flutter/data/entities/search_book.dart';

/// 书籍适配器 - 对应原 Android 项目的 BookAdapter.kt
///
/// TODO: 需要实现搜索结果的书籍列表项
class BookSearchAdapter extends StatelessWidget {
  final SearchBook book;
  final bool isInBookshelf;
  final VoidCallback? onTap;
  final VoidCallback? onAddToBookshelf;

  const BookSearchAdapter({
    super.key,
    required this.book,
    required this.isInBookshelf,
    this.onTap,
    this.onAddToBookshelf,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: _buildCover(),
      title: Text(book.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(book.author, style: Theme.of(context).textTheme.bodySmall),
          if (book.kind?.isNotEmpty ?? false)
            Text(
              book.kind!,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          Text(
            book.originName,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: Colors.grey),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
      trailing: isInBookshelf
          ? const Icon(Icons.check_circle, color: Colors.green)
          : IconButton(
              icon: const Icon(Icons.add),
              onPressed: onAddToBookshelf,
              tooltip: '加入书架',
            ),
      onTap: onTap,
    );
  }

  Widget _buildCover() {
    // TODO: 实现封面图片加载
    return Container(
      width: 60,
      height: 80,
      color: Colors.grey[300],
      child: const Icon(Icons.book),
    );
  }
}
