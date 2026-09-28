/// RSS 文章 ViewModel - 对应原项目的 RssArticlesViewModel.kt
library;

import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/rss_article.dart';
import 'package:legava/data/entities/rss_source.dart';
import 'package:legava/view_models/rss.dart';
import 'package:legava/models/debug.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'rss_articles_view_model.g.dart';

/// 给一批文章分配排序值，返回推进后的下一个可用值
///
/// 对应原项目 RssArticlesViewModel.kt Line 41-43 的
/// `rssArticle.order = order--` —— 注意是**后置自减**：
/// 先取当前值赋给文章，再把游标减一。
///
/// 于是返回时游标已经减掉了 articles.length。这一点至关重要：
/// 紧接着的 `clearOld(origin, sort, order)` 删的是 `order < :order`，
/// 只有 order 递减到「本次最后一条之下」，本次数据才不会被自己清掉。
///
/// 此前写成 `articles[i].order = order - i`（order 本身不变），
/// clearOld 拿到的阈值仍是起始值，于是除第一条外全部被判为旧数据删除
/// —— 表现为「调试显示解析出 4 条，页面只剩 1 条」。
///
/// 抽出为顶层纯函数是为了可直接单测（无需构造 ProviderContainer）。
int assignArticleOrder(List<RssArticle> articles, int startOrder) {
  var cursor = startOrder;
  for (var i = 0; i < articles.length; i++) {
    articles[i].order = cursor;
    cursor--;
  }
  return cursor;
}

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
///
/// 改为 family：以 sortUrl 为 key。
///
/// 此前多分类源的**所有分类页共用一个实例**，而 init() 会覆盖 sortName/sortUrl，
/// loadMore 又依赖实例上的 nextPageUrl 与 order。于是后初始化的分类会覆盖先前的，
/// 在某个分类翻页时实际加载的是另一个分类的下一页。
@Riverpod()
class RssArticlesViewModel extends _$RssArticlesViewModel {

  /// 数据库（经 provider 获取，测试可 override）
  /// 见 [appDatabaseProvider]——暴露的仍是同一个 appDb 单例，行为不变。
  AppDb get _appDb => ref.read(appDatabaseProvider);

  /// 分类名（每次进入分类页由 init 写入）
  ///
  /// 注意不要声明 `sortUrl` 字段：family 参数本身会由生成基类提供同名
  /// getter，再声明一个就是「覆盖继承成员」，且两者会各自独立变化。
  String sortName = '';
  int page = 1;
  int order = DateTime.now().millisecondsSinceEpoch;
  String? nextPageUrl;

  @override
  RssArticlesState build(String sortUrl) => const RssArticlesState();

  /// 初始化
  void init({required String sortName}) {
    this.sortName = sortName;
    // 必须清空状态：切换分类/订阅源时若不清，
    // 新页面会先渲染上一个分类的文章列表。
    state = const RssArticlesState();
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

      // 设置排序顺序（后置自减，见 assignArticleOrder 注释）
      order = assignArticleOrder(articles, order);

      // 保存到数据库
      await _appDb.rssArticleDao.insertRssArticle(articleList: articles);

      // 如果有下一页规则，清除旧数据
      if (rssSource.ruleNextPage != null &&
          rssSource.ruleNextPage!.isNotEmpty) {
        await _appDb.rssArticleDao.clearOld(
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
      final dbFirstArticle = await _appDb.rssArticleDao.get(
        firstArticle.origin,
        firstArticle.link,
      );

      final lastArticle = articles.last;
      final dbLastArticle = await _appDb.rssArticleDao.get(
        lastArticle.origin,
        lastArticle.link,
      );

      if (dbFirstArticle != null && dbLastArticle != null) {
        state = state.copyWith(isLoading: false, hasMore: false);
      } else {
        // 追加新文章（排序值接续当前 order 递减，保证跨页整体有序）
        order = assignArticleOrder(articles, order);
        await _appDb.rssArticleDao.appendRssArticle(articleList: articles);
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


