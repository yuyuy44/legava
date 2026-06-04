/// RSS 文章列表页面 - 对应原项目的 RssArticlesFragment.kt
library;

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/rss_article.dart';
import 'package:legado_flutter/data/entities/rss_source.dart';
import 'package:legado_flutter/ui/rss/article/base_rss_articles_adapter.dart';
import 'package:legado_flutter/ui/rss/article/rss_articles_adapter.dart';
import 'package:legado_flutter/ui/rss/article/rss_articles_adapter1.dart';
import 'package:legado_flutter/ui/rss/article/rss_articles_adapter2.dart';
import 'package:legado_flutter/ui/rss/article/rss_articles_view_model.dart';
import 'package:legado_flutter/ui/rss/article/rss_sort_view_model.dart';
import 'package:legado_flutter/ui/rss/read/read_rss_activity.dart';

/// RSS 文章列表页面
class RssArticlesScreen extends ConsumerStatefulWidget {
  final String sortName;
  final String sortUrl;
  final bool isGridLayout;
  final RssSource? rssSource;

  const RssArticlesScreen({
    super.key,
    required this.sortName,
    required this.sortUrl,
    this.isGridLayout = false,
    this.rssSource,
  });

  @override
  ConsumerState<RssArticlesScreen> createState() => _RssArticlesScreenState();
}

class _RssArticlesScreenState extends ConsumerState<RssArticlesScreen>
    implements RssArticlesCallback {
  final ScrollController _scrollController = ScrollController();
  List<RssArticle> _articles = [];
  StreamSubscription<List<RssArticle>>? _articlesSubscription;

  @override
  void initState() {
    super.initState();
    // 初始化 ViewModel
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref
          .read(rssArticlesViewModelProvider.notifier)
          .init(sortName: widget.sortName, sortUrl: widget.sortUrl);
      _loadArticles();
    });

    // 监听滚动
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _articlesSubscription?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  /// 监听数据库变化，使用 Stream 替代 .first
  void _listenArticlesStream() {
    _articlesSubscription?.cancel();
    final rssSource = widget.rssSource;
    if (rssSource == null) return;

    _articlesSubscription = appDb.rssArticleDao
        .flowByOriginSort(rssSource.sourceUrl, widget.sortName)
        .listen((articles) {
      if (mounted) {
        setState(() {
          _articles = articles;
        });
      }
    });
  }

  /// 监听滚动，实现加载更多
  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      _loadMore();
    }
  }

  /// 加载文章
  Future<void> _loadArticles() async {
    final rssSource = widget.rssSource;
    if (rssSource == null) return;

    // 启动 Stream 监听
    _listenArticlesStream();

    await ref
        .read(rssArticlesViewModelProvider.notifier)
        .loadArticles(rssSource);
  }

  /// 加载更多
  Future<void> _loadMore() async {
    final state = ref.read(rssArticlesViewModelProvider);
    if (state.isLoading || !state.hasMore) return;

    final rssSource = widget.rssSource;
    if (rssSource == null) return;

    await ref.read(rssArticlesViewModelProvider.notifier).loadMore(rssSource);
  }

  /// 下拉刷新
  Future<void> _onRefresh() async {
    await _loadArticles();
  }

  /// 根据 articleStyle 选择不同的适配器（对应原项目 RssSortViewModel Line 37-48）
  Widget _buildArticlesAdapter() {
    final articleStyle = widget.rssSource?.articleStyle ?? 0;

    switch (articleStyle) {
      case 1:
        return RssArticlesAdapter1(articles: _articles, callback: this);
      case 2:
        return RssArticlesAdapter2(articles: _articles, callback: this);
      case 0:
      default:
        return RssArticlesAdapter(articles: _articles, callback: this);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(rssArticlesViewModelProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.sortName),
        actions: [
          IconButton(
            icon: Icon(widget.isGridLayout ? Icons.view_list : Icons.grid_view),
            onPressed: () {
              // 切换布局模式（对应原项目 RssSortViewModel.switchLayout Line 37-48）
              ref.read(rssSortViewModelProvider.notifier).switchLayout();
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _onRefresh,
        child: state.isLoading && _articles.isEmpty
            ? const Center(child: CircularProgressIndicator())
            : _buildArticlesAdapter(),
      ),
      bottomNavigationBar: state.isLoading
          ? const LinearProgressIndicator()
          : null,
    );
  }

  @override
  void readRss(RssArticle rssArticle) {
    // 记录阅读历史（对应原项目 RssSortViewModel.read Line 50-59）
    ref
        .read(rssSortViewModelProvider.notifier)
        .readArticle(link: rssArticle.link, title: rssArticle.title);

    // 跳转到阅读页面（对应原项目 startActivity<ReadRssActivity> Line 152-156）
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => ReadRssActivity(
          title: rssArticle.title,
          origin: rssArticle.origin,
          link: rssArticle.link,
        ),
      ),
    );
  }

  @override
  bool get isGridLayout => widget.isGridLayout;
}
