/// RSS 文章列表页面 - 对应原项目的 RssArticlesFragment.kt
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/rss_article.dart';
import 'package:legava/data/entities/rss_source.dart';
import 'package:legava/helpers/config/theme_config.dart';
import 'package:legava/ui/rss/article/base_rss_articles_adapter.dart';
import 'package:legava/ui/rss/article/rss_articles_adapter.dart';
import 'package:legava/ui/rss/article/rss_articles_adapter1.dart';
import 'package:legava/ui/rss/article/rss_articles_adapter2.dart';
import 'package:legava/ui/rss/article/rss_articles_adapter3.dart';
import 'package:legava/ui/rss/article/rss_articles_adapter4.dart';
import 'package:legava/ui/rss/article/rss_articles_view_model.dart';
import 'package:legava/ui/rss/article/rss_read_record_view_model.dart';
import 'package:legava/ui/rss/read/read_rss_activity.dart';
import 'package:legava/helpers/rss/rss_video_url_resolver.dart';
import 'package:legava/ui/video/video_player_activity.dart';
import 'package:legava/ui/widget/recycler/load_more_view.dart';

/// RSS 文章列表页面
class RssArticlesScreen extends ConsumerStatefulWidget {
  final String sortName;
  final String sortUrl;
  final bool isGridLayout;
  final RssSource? rssSource;

  /// 搜索关键词（非空时按订阅源 searchUrl 搜索，对应上游 `key` 参数）
  final String keyword;

  const RssArticlesScreen({
    super.key,
    required this.sortName,
    required this.sortUrl,
    this.isGridLayout = false,
    this.rssSource,
    this.keyword = '',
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
  ///
  /// 初始必须是 idle：原项目 view_load_more.xml 里 rotate_loading 与 tv_text
  /// 默认都是 invisible —— 刚进页面时 footer **什么都不显示**，
  /// 转圈只在 scrollToBottom 真正发起加载之后才出现。
  LoadMoreState _loadMoreState = LoadMoreState.idle;
  String? _loadMoreErrorMsg;

  /// 是否还有下一页（取自 ViewModel）
  ///
  /// 必须单独记录，不能用 _loadMoreState 代替：后者同时承担「正在加载」的含义，
  /// 两者混淆会导致加载完成后（状态不再是 loading）滚到底部不再自动加载。
  /// 原项目对应的是 `loadMoreView.hasMore` 这个独立布尔量。
  bool _hasMore = true;

  @override
  void initState() {
    super.initState();
    // 初始化 ViewModel
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref
          .read(rssArticlesViewModelProvider(widget.sortUrl).notifier)
          .init(sortName: widget.sortName, keyword: widget.keyword);
      unawaited(_loadArticles());
    });

    // 监听滚动（对应原项目 recyclerView.addOnScrollListener）
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    unawaited(_articlesSubscription?.cancel());
    _scrollController.dispose();
    super.dispose();
  }

  /// 监听数据库变化，使用 Stream 替代 .first
  void _listenArticlesStream() {
    unawaited(_articlesSubscription?.cancel());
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
        .read(rssArticlesViewModelProvider(widget.sortUrl).notifier)
        .loadArticles(rssSource);
  }

  /// 滚动到底部加载更多（对应原项目 scrollToBottom）
  void _scrollToBottom({bool forceLoad = false}) {
    final state = ref.read(rssArticlesViewModelProvider(widget.sortUrl));
    if (state.isLoading) return;

    if ((_hasMore && _articles.isNotEmpty) || forceLoad) {
      // hasMore() 状态：显示加载中并加载更多
      setState(() {
        _loadMoreState = LoadMoreState.loading;
        _loadMoreErrorMsg = null;
      });
      final rssSource = widget.rssSource;
      if (rssSource != null) {
        unawaited(
          ref
              .read(rssArticlesViewModelProvider(widget.sortUrl).notifier)
              .loadMore(rssSource),
        );
      }
    }
  }

  /// 加载更多（点击 LoadMoreView 重试时调用，对应原项目 loadMoreView.setOnClickListener）
  Future<void> _loadMore() async {
    final state = ref.read(rssArticlesViewModelProvider(widget.sortUrl));
    if (state.isLoading) return;

    final rssSource = widget.rssSource;
    if (rssSource == null) return;

    setState(() {
      _loadMoreState = LoadMoreState.loading;
      _loadMoreErrorMsg = null;
    });

    await ref
        .read(rssArticlesViewModelProvider(widget.sortUrl).notifier)
        .loadMore(rssSource);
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
      case 3:
        // 瀑布流（对应上游 articleStyle == 3 的 StaggeredGridLayoutManager）
        return RssArticlesAdapter3(
          articles: _articles,
          callback: this,
          scrollController: _scrollController,
          loadMoreState: _loadMoreState,
          loadMoreErrorMsg: _loadMoreErrorMsg,
          onLoadMoreTap: _loadMore,
        );
      case 4:
        // 三列网格（对应上游 articleStyle == 4 的 GridLayoutManager(_, 3)）
        return RssArticlesAdapter4(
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
    final state = ref.watch(rssArticlesViewModelProvider(widget.sortUrl));

    // 监听 ViewModel 状态变化，更新 LoadMoreView 状态
    // 对应原项目 observeLiveBus 中 loadErrorLiveData 和 loadFinallyLiveData
    // 使用 ref.listen 替代在 build() 中调用 addPostFrameCallback + setState 的反模式
    ref.listen<RssArticlesState>(rssArticlesViewModelProvider(widget.sortUrl), (
      previous,
      next,
    ) {
      _hasMore = next.hasMore;

      if (next.error != null && _loadMoreState != LoadMoreState.error) {
        // 加载失败（对应原项目 loadMoreView.error(it)）
        if (!mounted) return;
        setState(() {
          _loadMoreState = LoadMoreState.error;
          _loadMoreErrorMsg = next.error;
        });
      } else if (!next.isLoading && !next.hasMore) {
        // 没有更多（对应原项目 loadMoreView.noMore()）
        if (!mounted) return;
        setState(() {
          _loadMoreState = LoadMoreState.noMore;
        });
      } else if (!next.isLoading &&
          next.hasMore &&
          _loadMoreState != LoadMoreState.idle) {
        // 加载完成且还有下一页：收起转圈，回到空闲。
        //
        // 原项目 LoadMoreView.hasMore() 内部会调 startLoad()，且加载成功后
        // 没有对应的 stopLoad()，于是转圈会一直转下去。这里让它收起——
        // 转圈只应在真正请求期间出现（配合上面的 _hasMore，再次滚到底部
        // 仍会自动加载下一页）。
        if (!mounted) return;
        setState(() {
          _loadMoreState = LoadMoreState.idle;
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
    unawaited(
      ref
          .read(rssReadRecordProvider.notifier)
          .readArticle(
            link: rssArticle.link,
            title: rssArticle.title,
            origin: rssArticle.origin,
            sort: rssArticle.sort,
            image: rssArticle.image,
            type: rssArticle.type,
            durPos: rssArticle.durPos,
            pubDate: rssArticle.pubDate,
          ),
    );

    // 上游 ReadRss.kt:49-75：type==2 的视频文章直接跳播放器，不进阅读页
    if (rssArticle.type == 2) {
      unawaited(_openVideoArticle(rssArticle));
      return;
    }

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

  /// 视频文章：解析正文直链后打开 RSS 播放页（阶段1已支持 RSS 分支）
  Future<void> _openVideoArticle(RssArticle article) async {
    final directUrl = RssVideoUrlResolver.fromArticle(article);
    if (!mounted) return;
    if (directUrl == null) {
      // 列表尚未加载正文：回退到阅读页，由正文 video 点击脚本打开播放器
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ReadRssActivity(
            title: article.title,
            origin: article.origin,
            link: article.link,
          ),
        ),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => VideoPlayerActivity(
          bookUrl: article.link,
          origin: article.origin,
          record: article.link,
          directUrl: directUrl,
          videoTitle: article.title,
        ),
      ),
    );
  }

  @override
  bool get isGridLayout => widget.isGridLayout;
}
