/// RSS 文章适配器样式1 - 对应原项目的 RssArticlesAdapter1.kt
///
/// 注意：此适配器与 RssArticlesAdapter 功能相同，仅布局样式不同
/// 在 Flutter 中通过参数控制布局，此处保留以对齐原项目结构
library;

import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:legava_flutter/data/entities/rss_article.dart';
import 'package:legava_flutter/ui/rss/article/base_rss_articles_adapter.dart';
import 'package:legava_flutter/ui/widget/recycler/load_more_view.dart';

/// RSS 文章适配器样式1（列表布局）
class RssArticlesAdapter1 extends StatefulWidget {
  final List<RssArticle> articles;
  final RssArticlesCallback callback;
  final ScrollController? scrollController;
  final LoadMoreState loadMoreState;
  final String? loadMoreErrorMsg;
  final VoidCallback? onLoadMoreTap;

  const RssArticlesAdapter1({
    super.key,
    required this.articles,
    required this.callback,
    this.scrollController,
    this.loadMoreState = LoadMoreState.loading,
    this.loadMoreErrorMsg,
    this.onLoadMoreTap,
  });

  @override
  State<RssArticlesAdapter1> createState() => _RssArticlesAdapter1State();
}

class _RssArticlesAdapter1State extends State<RssArticlesAdapter1> {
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

    return ListView.builder(
      controller: widget.scrollController,
      itemCount: widget.articles.length + 1,
      itemBuilder: (context, index) {
        if (index == widget.articles.length) {
          return _buildLoadMoreFooter();
        }
        return RepaintBoundary(child: _buildListItem(widget.articles[index]));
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

  /// 构建列表项（样式1：图片在上，标题在下 - 对应原项目 item_rss_article_1.xml）
  Widget _buildListItem(RssArticle article) {
    return InkWell(
      onTap: () => widget.callback.readRss(article),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 图片（顶部，对应原项目 image_view constraintTop_toTopOf="parent"）
          if (article.image != null && article.image!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12, left: 12, right: 12),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: Image.network(
                  article.image!,
                  cacheHeight: 440,
                  width: double.infinity,
                  height: 220,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) {
                    return Container(
                      width: double.infinity,
                      height: 220,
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
          // 标题（对应原项目 tv_title constraintTop_toBottomOf="@+id/image_view"）
          Padding(
            padding: const EdgeInsets.only(top: 12, left: 12, right: 12),
            child: Text(
              article.title,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: article.read ? Colors.grey : Colors.black87,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          // 日期（对应原项目 tv_pub_date constraintTop_toBottomOf="@+id/tv_title"）
          if (article.pubDate != null && article.pubDate!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10, left: 12, right: 12),
              child: Text(
                article.pubDate!,
                style: const TextStyle(
                  fontSize: 11,
                  color: Colors.grey,
                ),
                maxLines: 1,
              ),
            ),
          // 分割线（对应原项目 View constraintTop_toBottomOf="@+id/tv_pub_date"）
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: Divider(height: 8, thickness: 0.5),
          ),
        ],
      ),
    );
  }
}
