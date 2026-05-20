/// RSS 文章 ViewModel - 对应原项目的 RssArticlesViewModel.kt
library;

import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/rss_article.dart';
import 'package:legado_flutter/data/entities/rss_source.dart';
import 'package:legado_flutter/models/rss/rss.dart';
import 'package:legado_flutter/models/debug.dart';

/// RSS 文章状态
class RssArticlesState {
  final List<RssArticle> articles;
  final bool isLoading;
  final bool hasMore;
  final String? error;

  const RssArticlesState({
    this.articles = const [],
    this.isLoading = false,
    this.hasMore = true,
    this.error,
  });

  RssArticlesState copyWith({
    List<RssArticle>? articles,
    bool? isLoading,
    bool? hasMore,
    String? error,
  }) {
    return RssArticlesState(
      articles: articles ?? this.articles,
      isLoading: isLoading ?? this.isLoading,
      hasMore: hasMore ?? this.hasMore,
      error: error,
    );
  }
}

/// RSS 文章 ViewModel
class RssArticlesViewModel extends StateNotifier<RssArticlesState> {
  String sortName = '';
  String sortUrl = '';
  int page = 1;
  int order = DateTime.now().millisecondsSinceEpoch;
  String? nextPageUrl;

  RssArticlesViewModel() : super(const RssArticlesState());

  /// 初始化
  void init({required String sortName, required String sortUrl}) {
    this.sortName = sortName;
    this.sortUrl = sortUrl;
  }

  /// 加载文章
  Future<void> loadArticles(RssSource rssSource) async {
    try {
      state = state.copyWith(isLoading: true);
      page = 1;
      order = DateTime.now().millisecondsSinceEpoch;

      final (articles, nextUrl) = await RssNotifier.getArticlesAwait(
        sortName,
        sortUrl,
        rssSource,
        page,
      );

      // 设置排序顺序
      for (var i = 0; i < articles.length; i++) {
        articles[i].order = order - i;
      }

      // 保存到数据库
      await appDb.rssArticleDao.insertRssArticle(articleList: articles);

      // 如果有下一页规则，清除旧数据
      if (rssSource.ruleNextPage != null &&
          rssSource.ruleNextPage!.isNotEmpty) {
        await appDb.rssArticleDao.clearOld(
          rssSource.sourceUrl,
          sortName,
          order,
        );
      }

      final hasMore =
          articles.isNotEmpty &&
          rssSource.ruleNextPage != null &&
          rssSource.ruleNextPage!.isNotEmpty;

      nextPageUrl = nextUrl;
      state = state.copyWith(isLoading: false, hasMore: hasMore);
    } catch (e) {
      Debug.log(msg: 'RSS获取内容失败: $e', print: false);
      state = state.copyWith(
        isLoading: false,
        hasMore: false,
        error: e.toString(),
      );
    }
  }

  /// 加载更多
  Future<void> loadMore(RssSource rssSource) async {
    try {
      if (nextPageUrl == null || nextPageUrl!.isEmpty) {
        state = state.copyWith(hasMore: false);
        return;
      }

      state = state.copyWith(isLoading: true);
      page++;

      final (articles, nextUrl) = await RssNotifier.getArticlesAwait(
        sortName,
        nextPageUrl!,
        rssSource,
        page,
      );

      if (articles.isEmpty) {
        state = state.copyWith(isLoading: false, hasMore: false);
        return;
      }

      // 检查是否重复
      final firstArticle = articles.first;
      final dbFirstArticle = await appDb.rssArticleDao.get(
        firstArticle.origin,
        firstArticle.link,
      );

      final lastArticle = articles.last;
      final dbLastArticle = await appDb.rssArticleDao.get(
        lastArticle.origin,
        lastArticle.link,
      );

      if (dbFirstArticle != null && dbLastArticle != null) {
        state = state.copyWith(isLoading: false, hasMore: false);
      } else {
        // 追加新文章
        for (var i = 0; i < articles.length; i++) {
          articles[i].order = order - i;
        }
        await appDb.rssArticleDao.appendRssArticle(articleList: articles);
        nextPageUrl = nextUrl;
        state = state.copyWith(isLoading: false);
      }
    } catch (e) {
      Debug.log(msg: 'RSS加载更多失败: $e', print: false);
      state = state.copyWith(
        isLoading: false,
        hasMore: false,
        error: e.toString(),
      );
    }
  }
}

/// RssArticlesViewModel Provider
final rssArticlesViewModelProvider =
    StateNotifierProvider<RssArticlesViewModel, RssArticlesState>(
      (ref) => RssArticlesViewModel(),
    );
