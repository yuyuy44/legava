import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:legado_flutter/data/entities/search_book.dart';

/// 书籍搜索结果适配器 - 对应原 Android 项目的 SearchAdapter.kt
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
    // 实现封面图片加载（对应原项目 Line 91-97）
    if (book.coverUrl == null || book.coverUrl!.isEmpty) {
      // 无封面时显示默认图标
      return Container(
        width: 60,
        height: 80,
        decoration: BoxDecoration(
          color: Colors.grey[300],
          borderRadius: BorderRadius.circular(4),
        ),
        child: const Icon(Icons.book, size: 32, color: Colors.grey),
      );
    }

    // 有封面时加载网络图片
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: CachedNetworkImage(
        imageUrl: book.coverUrl!,
        width: 60,
        height: 80,
        fit: BoxFit.cover,
        placeholder: (context, url) => Container(
          width: 60,
          height: 80,
          decoration: BoxDecoration(
            color: Colors.grey[300],
            borderRadius: BorderRadius.circular(4),
          ),
          child: const Center(
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        ),
        errorWidget: (context, url, error) => Container(
          width: 60,
          height: 80,
          decoration: BoxDecoration(
            color: Colors.grey[300],
            borderRadius: BorderRadius.circular(4),
          ),
          child: const Icon(Icons.broken_image, size: 32, color: Colors.grey),
        ),
      ),
    );
  }
}
