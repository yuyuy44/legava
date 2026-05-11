/// RSS 文章适配器回调接口 - 对应原项目的 BaseRssArticlesAdapter.CallBack
library;

import 'package:legado_flutter/data/entities/rss_article.dart';

/// RSS 文章适配器回调接口
abstract class RssArticlesCallback {
  /// 阅读 RSS 文章
  void readRss(RssArticle rssArticle);

  /// 是否是网格布局
  bool get isGridLayout;
}
