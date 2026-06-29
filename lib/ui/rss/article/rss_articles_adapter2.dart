/// RSS 文章适配器样式2 - 对应原项目的 RssArticlesAdapter2.kt
///
/// 注意：此适配器与 RssArticlesAdapter 功能相同，仅布局样式不同
/// 在 Flutter 中通过参数控制布局，此处保留以对齐原项目结构
library;

import 'package:flutter/material.dart';
import 'package:legado_flutter/data/entities/rss_article.dart';
import 'package:legado_flutter/ui/rss/article/base_rss_articles_adapter.dart';
import 'package:legado_flutter/ui/widget/recycler/load_more_view.dart';

/// RSS 文章适配器样式2（卡片布局，图片在上）
class RssArticlesAdapter2 extends StatefulWidget {
  final List<RssArticle> articles;
  final RssArticlesCallback callback;
  final ScrollController? scrollController;
  final LoadMoreState loadMoreState;
  final String? loadMoreErrorMsg;
  final VoidCallback? onLoadMoreTap;

  const RssArticlesAdapter2({
    super.key,
    required this.articles,
    required this.callback,
    this.scrollController,
    this.loadMoreState = LoadMoreState.loading,
    this.loadMoreErrorMsg,
    this.onLoadMoreTap,
  });

  @override
  State<RssArticlesAdapter2> createState() => _RssArticlesAdapter2State();
}

class _RssArticlesAdapter2State extends State<RssArticlesAdapter2> {
  @override
  Widget build(BuildContext context) {
    if (widget.articles.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.rss_feed, size: 64, color: Colors.grey),
            SizedBox(height: 16),
            Text('暂无RSS文章', style: TextStyle(fontSize: 18, color: Colors.grey)),
          ],
        ),
      );
    }

    return ListView.builder(
      controller: widget.scrollController,
      itemCount: widget.articles.length + 1,
      itemBuilder: (context, index) {
        if (index == widget.articles.length) {
          return _buildLoadMoreFooter();
        }
        return RepaintBoundary(child: _buildCardItem(widget.articles[index]));
      },
    );
  }

  /// 构建加载更多底部视图（对应原项目 adapter.addFooterView { ViewLoadMoreBinding.bind(loadMoreView) }）
  Widget _buildLoadMoreFooter() {
    return LoadMoreView(
      state: widget.loadMoreState,
      errorMsg: widget.loadMoreErrorMsg,
      onTap: widget.onLoadMoreTap,
    );
  }

  /// 构建卡片项（样式2：图片在上，标题在下）
  Widget _buildCardItem(RssArticle article) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => widget.callback.readRss(article),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 图片（顶部）
            if (article.image != null && article.image!.isNotEmpty)
              AspectRatio(
                aspectRatio: 16 / 9,
                child: Image(
                  image: ResizeImage(NetworkImage(article.image!), width: 480),
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) {
                    return Container(
                      color: Colors.grey[200],
                      child: const Icon(Icons.broken_image, color: Colors.grey),
                    );
                  },
                ),
              )
            else
              AspectRatio(
                aspectRatio: 16 / 9,
                child: ColoredBox(
                  color: Colors.grey[200]!,
                  child: const Icon(
                    Icons.rss_feed,
                    color: Colors.grey,
                    size: 48,
                  ),
                ),
              ),
            // 标题和日期
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    article.title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: article.read ? Colors.grey : Colors.black87,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  if (article.pubDate != null && article.pubDate!.isNotEmpty)
                    Text(
                      article.pubDate!,
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
