/// RSS 文章适配器样式2 - 对应原项目的 RssArticlesAdapter2.kt
///
/// 注意：此适配器与 RssArticlesAdapter 功能相同，仅布局样式不同
/// 在 Flutter 中通过参数控制布局，此处保留以对齐原项目结构
library;

import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:legava_flutter/data/entities/rss_article.dart';
import 'package:legava_flutter/ui/rss/article/base_rss_articles_adapter.dart';
import 'package:legava_flutter/ui/widget/recycler/load_more_view.dart';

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
      // 用主题 outline 色替代固定的 Colors.grey，保证深色模式下对比度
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
                      color: Theme.of(
                        context,
                      ).colorScheme.surfaceContainerHighest,
                      child: Icon(
                        Icons.broken_image,
                        color: Theme.of(context).colorScheme.outline,
                      ),
                    );
                  },
                ),
              )
            else
              AspectRatio(
                aspectRatio: 16 / 9,
                child: ColoredBox(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  child: Icon(
                    Icons.rss_feed,
                    color: Theme.of(context).colorScheme.outline,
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
                      // 原先未读固定 black87：深色模式下深色标题在深色背景上几乎不可见
                      color: _titleColor(context, article.read),
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  if (article.pubDate != null && article.pubDate!.isNotEmpty)
                    Text(
                      article.pubDate!,
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(
                          context,
                        ).textTheme.bodySmall?.color?.withValues(alpha: 0.6),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 文章标题颜色：未读用主题正文色，已读降低不透明度以示区分
  ///
  /// 原先未读固定 Colors.black87、已读固定 Colors.grey，
  /// 两者在深色模式下都缺乏足够对比度。
  Color _titleColor(BuildContext context, bool read) {
    final base =
        Theme.of(context).textTheme.bodyLarge?.color ??
        Theme.of(context).colorScheme.onSurface;
    return read ? base.withValues(alpha: 0.5) : base;
  }
}
