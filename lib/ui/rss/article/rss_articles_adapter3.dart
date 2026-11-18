/// RSS 文章适配器样式3 - 瀑布流
///
/// 对应原项目 `RssArticlesFragment` 的 `articleStyle == 3` 分支：
/// `StaggeredGridLayoutManager`，竖屏 2 列 / 横屏 3 列，卡间距 20/30。
/// Flutter 用 flutter_staggered_grid_view 的 MasonryGridView 等价实现。
library;

import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:legava/data/entities/rss_article.dart';
import 'package:legava/ui/rss/article/base_rss_articles_adapter.dart';
import 'package:legava/ui/widget/recycler/load_more_view.dart';

/// RSS 文章适配器样式3（瀑布流：竖屏 2 列 / 横屏 3 列）
class RssArticlesAdapter3 extends StatefulWidget {
  final List<RssArticle> articles;
  final RssArticlesCallback callback;
  final ScrollController? scrollController;
  final LoadMoreState loadMoreState;
  final String? loadMoreErrorMsg;
  final VoidCallback? onLoadMoreTap;

  const RssArticlesAdapter3({
    super.key,
    required this.articles,
    required this.callback,
    this.scrollController,
    this.loadMoreState = LoadMoreState.idle,
    this.loadMoreErrorMsg,
    this.onLoadMoreTap,
  });

  @override
  State<RssArticlesAdapter3> createState() => _RssArticlesAdapter3State();
}

class _RssArticlesAdapter3State extends State<RssArticlesAdapter3> {
  @override
  Widget build(BuildContext context) {
    if (widget.articles.isEmpty) {
      final outline = Theme.of(context).colorScheme.outline;
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.rss_feed, size: 64, color: outline),
            const SizedBox(height: 16),
            Text(
              'no_rss_articles'.getString(context),
              style: TextStyle(fontSize: 18, color: outline),
            ),
          ],
        ),
      );
    }

    // 对应上游横屏 3 列 / 竖屏 2 列
    final crossAxisCount = MediaQuery.orientationOf(context) ==
            Orientation.landscape
        ? 3
        : 2;

    return MasonryGridView.count(
      controller: widget.scrollController,
      // 上游 setPadding(20, 0, 20, 0) + itemOffsets(20, 30, 20, 30)
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 30),
      crossAxisCount: crossAxisCount,
      crossAxisSpacing: 20,
      mainAxisSpacing: 30,
      itemCount: widget.articles.length + 1,
      itemBuilder: (context, index) {
        if (index == widget.articles.length) {
          return _buildLoadMoreFooter();
        }
        return RepaintBoundary(child: _buildMasonryItem(widget.articles[index]));
      },
    );
  }

  Widget _buildLoadMoreFooter() {
    return LoadMoreView(
      state: widget.loadMoreState,
      errorMsg: widget.loadMoreErrorMsg,
      onTap: widget.onLoadMoreTap,
    );
  }

  /// 瀑布流卡片：图片保持原始宽高比，标题与日期自然撑高
  Widget _buildMasonryItem(RssArticle article) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => widget.callback.readRss(article),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (article.image != null && article.image!.isNotEmpty)
              Image(
                image: ResizeImage(NetworkImage(article.image!), width: 480),
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => ColoredBox(
                  color: theme.colorScheme.surfaceContainerHighest,
                  child: Icon(Icons.broken_image, color: theme.colorScheme.outline),
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    article.title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: _titleColor(context, article.read),
                    ),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (article.pubDate != null && article.pubDate!.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      article.pubDate!,
                      style: TextStyle(
                        fontSize: 11,
                        color: theme.textTheme.bodySmall?.color?.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _titleColor(BuildContext context, bool read) {
    final base =
        Theme.of(context).textTheme.bodyLarge?.color ??
        Theme.of(context).colorScheme.onSurface;
    return read ? base.withValues(alpha: 0.5) : base;
  }
}
