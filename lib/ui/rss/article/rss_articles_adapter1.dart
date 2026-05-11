/// RSS 文章适配器样式1 - 对应原项目的 RssArticlesAdapter1.kt
///
/// 注意：此适配器与 RssArticlesAdapter 功能相同，仅布局样式不同
/// 在 Flutter 中通过参数控制布局，此处保留以对齐原项目结构
library;

import 'package:flutter/material.dart';
import 'package:legado_flutter/data/entities/rss_article.dart';
import 'package:legado_flutter/ui/rss/article/base_rss_articles_adapter.dart';

/// RSS 文章适配器样式1（列表布局）
class RssArticlesAdapter1 extends StatefulWidget {
  final List<RssArticle> articles;
  final RssArticlesCallback callback;

  const RssArticlesAdapter1({
    super.key,
    required this.articles,
    required this.callback,
  });

  @override
  State<RssArticlesAdapter1> createState() => _RssArticlesAdapter1State();
}

class _RssArticlesAdapter1State extends State<RssArticlesAdapter1> {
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
      itemCount: widget.articles.length,
      itemBuilder: (context, index) {
        return _buildListItem(widget.articles[index]);
      },
    );
  }

  /// 构建列表项（样式1：左侧图片，右侧标题）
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
              // 图片（左侧）
              if (article.image != null && article.image!.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: Image.network(
                      article.image!,
                      width: 100,
                      height: 100,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return Container(
                          width: 100,
                          height: 100,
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
                      maxLines: 3,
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
            ],
          ),
        ),
      ),
    );
  }
}
