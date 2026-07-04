/// RSS 文章列表页面 - 对应原项目的 RssArticlesFragment.kt
library;

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/rss_article.dart';
import 'package:legado_flutter/data/entities/rss_source.dart';
import 'package:legado_flutter/helpers/config/theme_config.dart';
import 'package:legado_flutter/ui/rss/article/base_rss_articles_adapter.dart';
import 'package:legado_flutter/ui/rss/article/rss_articles_adapter.dart';
import 'package:legado_flutter/ui/rss/article/rss_articles_adapter1.dart';
import 'package:legado_flutter/ui/rss/article/rss_articles_adapter2.dart';
import 'package:legado_flutter/ui/rss/article/rss_articles_view_model.dart';
import 'package:legado_flutter/ui/rss/article/rss_sort_view_model.dart';
import 'package:legado_flutter/ui/rss/read/read_rss_activity.dart';
import 'package:legado_flutter/ui/widget/recycler/load_more_view.dart';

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

  /// LoadMoreView 状态（对应原项目 loadMoreView）
  LoadMoreState _loadMoreState = LoadMoreState.loading;
  String? _loadMoreErrorMsg;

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

    // 监听滚动（对应原项目 recyclerView.addOnScrollListener）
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

  /// 监听滚动，实现加载更多（对应原项目 onScrolled 判断 canScrollVertically(1)）
  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      _scrollToBottom();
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

  /// 滚动到底部加载更多（对应原项目 scrollToBottom）
  void _scrollToBottom({bool forceLoad = false}) {
    final state = ref.read(rssArticlesViewModelProvider);
    if (state.isLoading) return;

    if ((_loadMoreState == LoadMoreState.loading && _articles.isNotEmpty) ||
        forceLoad) {
      // hasMore() 状态：显示加载中并加载更多
      setState(() {
        _loadMoreState = LoadMoreState.loading;
        _loadMoreErrorMsg = null;
      });
      final rssSource = widget.rssSource;
      if (rssSource != null) {
        ref.read(rssArticlesViewModelProvider.notifier).loadMore(rssSource);
      }
    }
  }

  /// 加载更多（点击 LoadMoreView 重试时调用，对应原项目 loadMoreView.setOnClickListener）
  Future<void> _loadMore() async {
    final state = ref.read(rssArticlesViewModelProvider);
    if (state.isLoading) return;

    final rssSource = widget.rssSource;
    if (rssSource == null) return;

    setState(() {
      _loadMoreState = LoadMoreState.loading;
      _loadMoreErrorMsg = null;
    });

    await ref.read(rssArticlesViewModelProvider.notifier).loadMore(rssSource);
  }

  /// 下拉刷新
  Future<void> _onRefresh() async {
    setState(() {
      _loadMoreState = LoadMoreState.loading;
      _loadMoreErrorMsg = null;
    });
    await _loadArticles();
  }

  /// 根据 articleStyle 选择不同的适配器（对应原项目 RssSortViewModel Line 37-48）
  Widget _buildArticlesAdapter() {
    final articleStyle = widget.rssSource?.articleStyle ?? 0;

    switch (articleStyle) {
      case 1:
        return RssArticlesAdapter1(
          articles: _articles,
          callback: this,
          scrollController: _scrollController,
          loadMoreState: _loadMoreState,
          loadMoreErrorMsg: _loadMoreErrorMsg,
          onLoadMoreTap: _loadMore,
        );
      case 2:
        return RssArticlesAdapter2(
          articles: _articles,
          callback: this,
          scrollController: _scrollController,
          loadMoreState: _loadMoreState,
          loadMoreErrorMsg: _loadMoreErrorMsg,
          onLoadMoreTap: _loadMore,
        );
      case 0:
      default:
        return RssArticlesAdapter(
          articles: _articles,
          callback: this,
          scrollController: _scrollController,
          loadMoreState: _loadMoreState,
          loadMoreErrorMsg: _loadMoreErrorMsg,
          onLoadMoreTap: _loadMore,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(rssArticlesViewModelProvider);

    // 监听 ViewModel 状态变化，更新 LoadMoreView 状态
    // 对应原项目 observeLiveBus 中 loadErrorLiveData 和 loadFinallyLiveData
    // 使用 ref.listen 替代在 build() 中调用 addPostFrameCallback + setState 的反模式
    ref.listen<RssArticlesState>(rssArticlesViewModelProvider, (previous, next) {
      if (next.error != null && _loadMoreState != LoadMoreState.error) {
        // 加载失败（对应原项目 loadMoreView.error(it)）
        if (!mounted) return;
        setState(() {
          _loadMoreState = LoadMoreState.error;
          _loadMoreErrorMsg = next.error;
        });
      } else if (!next.isLoading &&
          !next.hasMore &&
          _loadMoreState != LoadMoreState.noMore &&
          _loadMoreState != LoadMoreState.error) {
        // 没有更多（对应原项目 loadMoreView.noMore()）
        if (!mounted) return;
        setState(() {
          _loadMoreState = LoadMoreState.noMore;
        });
      } else if (next.hasMore &&
          !next.isLoading &&
          _loadMoreState == LoadMoreState.noMore) {
        // 有更多数据但状态还是 noMore，重置为 loading（对应原项目 loadMoreView.hasMore()）
        if (!mounted) return;
        setState(() {
          _loadMoreState = LoadMoreState.loading;
        });
      }
    });

    return RefreshIndicator(
      // 对齐原项目 RssArticlesFragment.kt:71: setColorSchemeColors(accentColor)
      color: Color(ThemeConfig.getAccentColor()),
      onRefresh: _onRefresh,
      child: state.isLoading && _articles.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : _buildArticlesAdapter(),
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
