/// RSS 文章适配器 - 对应原项目的 RssArticlesAdapter.kt
library;

import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:legava_flutter/data/entities/rss_article.dart';
import 'package:legava_flutter/ui/rss/article/base_rss_articles_adapter.dart';
import 'package:legava_flutter/ui/widget/recycler/load_more_view.dart';

/// RSS 文章适配器
class RssArticlesAdapter extends StatefulWidget {
  final List<RssArticle> articles;
  final RssArticlesCallback callback;
  final ScrollController? scrollController;
  final LoadMoreState loadMoreState;
  final String? loadMoreErrorMsg;
  final VoidCallback? onLoadMoreTap;

  const RssArticlesAdapter({
    super.key,
    required this.articles,
    required this.callback,
    this.scrollController,
    this.loadMoreState = LoadMoreState.loading,
    this.loadMoreErrorMsg,
    this.onLoadMoreTap,
  });

  @override
  State<RssArticlesAdapter> createState() => _RssArticlesAdapterState();
}

class _RssArticlesAdapterState extends State<RssArticlesAdapter> {
  @override
  Widget build(BuildContext context) {
    if (widget.articles.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.rss_feed, size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            Text('no_rss_articles'.getString(context), style: const TextStyle(fontSize: 18, color: Colors.grey)),
          ],
        ),
      );
    }

    if (widget.callback.isGridLayout) {
      // 网格布局（对应原项目 GridLayoutManager(context, 2)）
      return GridView.builder(
        controller: widget.scrollController,
        padding: const EdgeInsets.all(8),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
          childAspectRatio: 0.75,
        ),
        itemCount: widget.articles.length + 1,
        itemBuilder: (context, index) {
          if (index == widget.articles.length) {
            return _buildLoadMoreFooter();
          }
          // RepaintBoundary 隔离 item 渲染，对齐原项目 RecyclerView ViewHolder
          return RepaintBoundary(child: _buildGridItem(widget.articles[index]));
        },
      );
    } else {
      // 列表布局（对应原项目 LinearLayoutManager）
      return ListView.builder(
        controller: widget.scrollController,
        itemCount: widget.articles.length + 1,
        itemBuilder: (context, index) {
          if (index == widget.articles.length) {
            return _buildLoadMoreFooter();
          }
          // RepaintBoundary 隔离 item 渲染，对齐原项目 RecyclerView ViewHolder
          return RepaintBoundary(child: _buildListItem(widget.articles[index]));
        },
      );
    }
  }

  /// 构建加载更多底部视图（对应原项目 adapter.addFooterView { ViewLoadMoreBinding.bind(loadMoreView) }）
  Widget _buildLoadMoreFooter() {
    return LoadMoreView(
      state: widget.loadMoreState,
      errorMsg: widget.loadMoreErrorMsg,
      onTap: widget.onLoadMoreTap,
    );
  }

  /// 构建列表项
  Widget _buildListItem(RssArticle article) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: InkWell(
        onTap: () => widget.callback.readRss(article),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 标题和日期
              Expanded(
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
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.grey,
                        ),
                      ),
                  ],
                ),
              ),
              // 图片
              if (article.image != null && article.image!.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: Image.network(
                      article.image!,
                      cacheWidth: 160,
                      width: 80,
                      height: 80,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return Container(
                          width: 80,
                          height: 80,
                          color: Colors.grey[200],
                          child: const Icon(
                            Icons.broken_image,
                            color: Colors.grey,
                          ),
                        );
                      },
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// 构建网格项
  Widget _buildGridItem(RssArticle article) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => widget.callback.readRss(article),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 图片
            if (article.image != null && article.image!.isNotEmpty)
              AspectRatio(
                aspectRatio: 16 / 9,
                child: Image(
                  image: ResizeImage(NetworkImage(article.image!), width: 480),
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) {
                    return ColoredBox(
                      color: Colors.grey[200]!,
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
            // 标题
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                article.title,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: article.read ? Colors.grey : Colors.black87,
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
}
