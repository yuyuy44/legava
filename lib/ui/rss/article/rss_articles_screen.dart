/// RSS 文章列表页面 - 对应原项目的 RssArticlesFragment.kt
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/rss_article.dart';
import 'package:legado_flutter/data/entities/rss_source.dart';
import 'package:legado_flutter/ui/rss/article/base_rss_articles_adapter.dart';
import 'package:legado_flutter/ui/rss/article/rss_articles_adapter.dart';
import 'package:legado_flutter/ui/rss/article/rss_articles_view_model.dart';
// TODO: 实现 ReadRssActivity
// import 'package:legado_flutter/ui/rss/read/read_rss_activity.dart';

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
    _scrollController.dispose();
    super.dispose();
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

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(rssArticlesViewModelProvider);

    // 监听数据库变化
    ref.listenManual(
      FutureProvider.autoDispose<List<RssArticle>>((ref) async {
        final rssSource = widget.rssSource;
        if (rssSource == null) {
          return [];
        }
        return await appDb.rssArticleDao.flowByOriginSort(
          rssSource.sourceUrl,
          widget.sortName,
        );
      }),
      (previous, next) {
        if (next.hasValue) {
          setState(() {
            _articles = next.value!;
          });
        }
      },
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.sortName),
        actions: [
          IconButton(
            icon: Icon(widget.isGridLayout ? Icons.view_list : Icons.grid_view),
            onPressed: () {
              // TODO: 切换布局模式
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _onRefresh,
        child: state.isLoading && _articles.isEmpty
            ? const Center(child: CircularProgressIndicator())
            : RssArticlesAdapter(articles: _articles, callback: this),
      ),
      bottomNavigationBar: state.isLoading
          ? const LinearProgressIndicator()
          : null,
    );
  }

  @override
  void readRss(RssArticle rssArticle) {
    // 标记为已读
    rssArticle.read = true;
    appDb.rssArticleDao.update(rssArticle);

    // TODO: 跳转到阅读页面
    // Navigator.of(context).push(
    //   MaterialPageRoute(
    //     builder: (context) => ReadRssActivity(
    //       title: rssArticle.title ?? '',
    //       origin: rssArticle.origin ?? '',
    //       link: rssArticle.link ?? '',
    //     ),
    //   ),
    // );

    // 临时提示
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('阅读: ${rssArticle.title}')));
  }

  @override
  bool get isGridLayout => widget.isGridLayout;
}
