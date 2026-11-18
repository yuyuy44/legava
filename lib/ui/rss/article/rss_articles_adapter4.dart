/// RSS 文章适配器样式4 - 三列网格
///
/// 对应原项目 `RssArticlesFragment` 的 `articleStyle == 4` 分支：
/// `GridLayoutManager(context, 3)`，padding 4dp。
/// 卡片沿用样式2的「图片在上、标题在下」，只改列数与间距。
library;

import 'package:material_ui/material_ui.dart';
import 'package:legava/data/entities/rss_article.dart';
import 'package:legava/ui/rss/article/base_rss_articles_adapter.dart';
import 'package:legava/ui/widget/recycler/load_more_view.dart';

/// RSS 文章适配器样式4（三列网格）
class RssArticlesAdapter4 extends StatefulWidget {
  final List<RssArticle> articles;
  final RssArticlesCallback callback;
  final ScrollController? scrollController;
  final LoadMoreState loadMoreState;
  final String? loadMoreErrorMsg;
  final VoidCallback? onLoadMoreTap;

  const RssArticlesAdapter4({
    super.key,
    required this.articles,
    required this.callback,
    this.scrollController,
    this.loadMoreState = LoadMoreState.idle,
    this.loadMoreErrorMsg,
    this.onLoadMoreTap,
  });

  @override
  State<RssArticlesAdapter4> createState() => _RssArticlesAdapter4State();
}

class _RssArticlesAdapter4State extends State<RssArticlesAdapter4> {
  @override
  Widget build(BuildContext context) {
    if (widget.articles.isEmpty) {
      return const SizedBox.shrink();
    }

    return GridView.builder(
      controller: widget.scrollController,
      padding: const EdgeInsets.all(4),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 4,
        mainAxisSpacing: 4,
        childAspectRatio: 0.75,
      ),
      itemCount: widget.articles.length + 1,
      itemBuilder: (context, index) {
        if (index == widget.articles.length) {
          return LoadMoreView(
            state: widget.loadMoreState,
            errorMsg: widget.loadMoreErrorMsg,
            onTap: widget.onLoadMoreTap,
          );
        }
        return RepaintBoundary(child: _buildGridItem(widget.articles[index]));
      },
    );
  }

  Widget _buildGridItem(RssArticle article) {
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
              AspectRatio(
                aspectRatio: 16 / 9,
                child: Image(
                  image: ResizeImage(NetworkImage(article.image!), width: 320),
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => ColoredBox(
                    color: theme.colorScheme.surfaceContainerHighest,
                    child: Icon(Icons.broken_image, color: theme.colorScheme.outline),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(6),
              child: Text(
                article.title,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: _titleColor(context, article.read),
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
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
