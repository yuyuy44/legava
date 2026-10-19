/// RSS订阅服务 - 对应原 Android 项目的 model/rss/Rss.kt
///
/// 负责RSS文章获取、内容解析等功能
library;

import 'package:legava/data/entities/rss_source.dart';
import 'package:legava/data/entities/rss_article.dart';
import 'package:legava/models/analyze_rule/analyze_url.dart'; // 添加 AnalyzeUrl
import 'package:legava/models/analyze_rule/analyze_rule_tool.dart'; // 添加 AnalyzeRule
import 'package:legava/models/rss/rss_parser_by_rule.dart'; // 添加 RssParserByRule
import 'package:legava/utils/network_utils.dart'; // 添加 NetworkUtils
import 'package:legava/models/debug.dart'; // 添加 Debug
import 'package:legava/helpers/http/str_response.dart'; // 添加 StrResponse
import 'package:legava/models/analyze_rule/rule_data.dart'; // RuleData
import 'package:legava/utils/app_i18n.dart'; // AppI18n

import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'rss.g.dart';

/// RSS状态
class RssState {
  /// 当前订阅源
  final RssSource? currentSource;

  /// 文章列表
  final List<RssArticle> articles;

  /// 是否正在加载
  final bool isLoading;

  /// 当前页码
  final int currentPage;

  /// 是否有更多数据
  final bool hasMore;

  /// 文章内容
  final String? articleContent;

  /// 是否正在加载内容
  final bool isLoadingContent;

  /// 错误信息
  final String? error;

  const RssState({
    this.currentSource,
    this.articles = const [],
    this.isLoading = false,
    this.currentPage = 1,
    this.hasMore = true,
    this.articleContent,
    this.isLoadingContent = false,
    this.error,
  });

  RssState copyWith({
    RssSource? currentSource,
    List<RssArticle>? articles,
    bool? isLoading,
    int? currentPage,
    bool? hasMore,
    String? articleContent,
    bool? isLoadingContent,
    String? error,
  }) {
    return RssState(
      currentSource: currentSource ?? this.currentSource,
      articles: articles ?? this.articles,
      isLoading: isLoading ?? this.isLoading,
      currentPage: currentPage ?? this.currentPage,
      hasMore: hasMore ?? this.hasMore,
      articleContent: articleContent ?? this.articleContent,
      isLoadingContent: isLoadingContent ?? this.isLoadingContent,
      error: error,
    );
  }
}

/// RSS Notifier
@Riverpod(keepAlive: true)
class RssNotifier extends _$RssNotifier {
  @override
  RssState build() => const RssState();

  /// 获取RSS文章列表（对应原项目 Rss.getArticlesAwait Line 34-52）
  ///
  /// [sortName] 分类名称
  /// [sortUrl] 分类URL
  /// [rssSource] 订阅源
  /// [page] 页码
  ///
  /// 返回: (文章列表, 下一页URL)
  static Future<(List<RssArticle>, String?)> getArticlesAwait(
    String sortName,
    String sortUrl,
    RssSource rssSource,
    int page,
  ) async {
    // 创建 RuleData 实例（对应原项目 Line 40）
    final ruleData = RuleData('', null);

    // 构建请求URL（对应原项目 Line 41-48）
    final analyzeUrl = AnalyzeUrl(
      mUrl: sortUrl,
      page: page,
      source: rssSource,
      ruleData: ruleData,
      hasLoginHeader: false,
    );

    // 发送HTTP请求（对应原项目 Line 49）
    final res = await _getResponseWithLoginCheck(analyzeUrl, rssSource);

    // 检测重定向（对应原项目 Line 50）
    checkRedirect(rssSource, res);

    // 解析XML/HTML（对应原项目 Line 51）
    return await RssParserByRule.parseXML(
      sortName: sortName,
      sortUrl: sortUrl,
      redirectUrl: res.url,
      body: res.body,
      rssSource: rssSource,
      ruleData: ruleData,
    );
  }

  /// 获取RSS文章内容（对应原项目 Rss.getContentAwait Line 66-89）
  ///
  /// [rssArticle] RSS文章
  /// [ruleContent] 内容规则
  /// [rssSource] 订阅源
  ///
  /// 返回: 文章内容
  static Future<String> getContentAwait(
    RssArticle rssArticle,
    String ruleContent,
    RssSource rssSource,
  ) async {
    // 构建请求URL（对应原项目 Line 71-78）
    final analyzeUrl = AnalyzeUrl(
      mUrl: rssArticle.link,
      baseUrl: rssArticle.origin,
      source: rssSource,
      ruleData: rssArticle,
      hasLoginHeader: false,
    );

    // 发送HTTP请求（对应原项目 Line 79）
    final res = await _getResponseWithLoginCheck(analyzeUrl, rssSource);

    // 检测重定向（对应原项目 Line 80）
    checkRedirect(rssSource, res);

    // 记录调试信息（对应原项目 Line 81-82）
    Debug.log(
      sourceUrl: rssSource.sourceUrl,
      msg: '≡获取成功:${rssSource.sourceUrl}',
    );
    Debug.log(sourceUrl: rssSource.sourceUrl, msg: res.body ?? '', state: 20);

    // 创建AnalyzeRule实例（对应原项目 Line 83-88）
    final analyzeRule = AnalyzeRule(ruleData: rssArticle, source: rssSource);
    analyzeRule
        .setContent(res.body)
        .setBaseUrl(
          NetworkUtils.getAbsoluteURL(rssArticle.origin, rssArticle.link),
        )
        .setRedirectUrl(res.url);

    // 提取内容
    return await analyzeRule.getStringAsync(ruleContent);
  }

  /// 请求 RSS 页面并执行订阅源登录检查规则（对应上游 Rss.kt 57-81）
  ///
  /// - 请求成功：若配置了 loginCheckJs，则把响应对象注入 `result` 执行一次；
  ///   脚本返回新的 StrResponse 时使用新响应，否则保留原响应。
  /// - 请求失败：同样注入一个 code=500 的错误响应执行一次，允许脚本重新
  ///   登录并返回可用响应；脚本仍返回 500 / 抛错时重新抛出原异常。
  static Future<StrResponse> _getResponseWithLoginCheck(
    AnalyzeUrl analyzeUrl,
    RssSource rssSource,
  ) async {
    final checkJs = rssSource.loginCheckJs;
    final hasCheck = checkJs != null && checkJs.trim().isNotEmpty;

    try {
      final res = await analyzeUrl.getStrResponseAwait();
      if (!hasCheck) return res;
      final checked = await analyzeUrl.evalJSAsync(checkJs, result: res);
      return checked is StrResponse ? checked : res;
    } catch (e) {
      if (!hasCheck) rethrow;

      // 对应上游 analyzeUrl.getErrStrResponse(throwable)：
      // 本端暂无该工厂，构造一个等价的错误响应供登录脚本判断。
      final errResponse = StrResponse(
        body: e.toString(),
        url: analyzeUrl.url,
        code: 500,
        message: e.toString(),
      );
      final checked = await analyzeUrl.evalJSAsync(checkJs, result: errResponse);
      if (checked is StrResponse && checked.code != 500) {
        return checked;
      }
      rethrow;
    }
  }

  /// 检测重定向（对应原项目 Rss.checkRedirect Line 94-102）
  static void checkRedirect(RssSource rssSource, StrResponse response) {
    if (response.dioResponse != null &&
        response.dioResponse!.realUri.toString() != response.url) {
      Debug.log(sourceUrl: rssSource.sourceUrl, msg: '≡检测到重定向');
      Debug.log(sourceUrl: rssSource.sourceUrl, msg: '┌重定向后地址');
      Debug.log(sourceUrl: rssSource.sourceUrl, msg: '└${response.url}');
    }
  }

  /// 设置订阅源
  void setSource(RssSource source) {
    state = state.copyWith(
      currentSource: source,
      articles: [],
      currentPage: 1,
      hasMore: true,
    );
  }

  /// 获取文章列表（对应原项目 Rss.getArticlesAwait）
  Future<void> getArticles({int page = 1, bool loadMore = false}) async {
    if (state.currentSource == null) {
      state = state.copyWith(error: AppI18n.t('no_rss_source_set'));
      return;
    }

    state = state.copyWith(isLoading: !loadMore);

    try {
      final rssSource = state.currentSource!;

      // 构建请求URL（对应原项目 Line 41-48）
      final sortUrl = rssSource.sortUrl ?? rssSource.sourceUrl;

      final ruleData = RuleData('', null);

      final analyzeUrl = AnalyzeUrl(
        mUrl: sortUrl,
        page: page,
        source: rssSource,
        ruleData: ruleData,
        hasLoginHeader: false,
      );

      // 发送HTTP请求（对应原项目 Line 49）
      final res = await _getResponseWithLoginCheck(analyzeUrl, rssSource);

      // 检测重定向（对应原项目 Line 50）
      _checkRedirect(rssSource, res);

      // 解析XML/HTML（对应原项目 Line 51）
      final (articles, nextUrl) = await RssParserByRule.parseXML(
        sortName: rssSource.sourceName,
        sortUrl: sortUrl,
        redirectUrl: res.url,
        body: res.body,
        rssSource: rssSource,
        ruleData: ruleData,
      );

      state = state.copyWith(
        isLoading: false,
        articles: loadMore ? [...state.articles, ...articles] : articles,
        currentPage: page,
        hasMore: nextUrl != null && nextUrl.isNotEmpty,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: AppI18n.tFormat('get_articles_failed_arg', [e]),
      );
    }
  }

  /// 检测重定向（对应原项目 Rss.checkRedirect）
  void _checkRedirect(RssSource rssSource, StrResponse response) {
    // Dart的HTTP客户端会自动处理重定向
    // 这里可以记录日志用于调试
    if (response.dioResponse != null &&
        response.dioResponse!.realUri.toString() != response.url) {
      Debug.log(sourceUrl: rssSource.sourceUrl, msg: '≡检测到重定向');
      Debug.log(sourceUrl: rssSource.sourceUrl, msg: '┌重定向后地址');
      Debug.log(sourceUrl: rssSource.sourceUrl, msg: '└${response.url}');
    }
  }

  /// 加载更多
  Future<void> loadMore() async {
    if (!state.hasMore || state.isLoading) return;
    await getArticles(page: state.currentPage + 1, loadMore: true);
  }

  /// 获取文章内容（对应原项目 Rss.getContentAwait）
  Future<void> getArticleContent(RssArticle article) async {
    if (state.currentSource == null) {
      state = state.copyWith(error: AppI18n.t('no_rss_source_set'));
      return;
    }

    state = state.copyWith(isLoadingContent: true);

    try {
      final rssSource = state.currentSource!;
      final ruleContent = rssSource.ruleContent;

      // 如果没有内容规则，直接使用文章描述
      if (ruleContent == null || ruleContent.isEmpty) {
        state = state.copyWith(
          isLoadingContent: false,
          articleContent: article.description ?? '',
        );
        return;
      }

      // 构建请求URL（对应原项目 Line 71-78）
      final analyzeUrl = AnalyzeUrl(
        mUrl: article.link,
        baseUrl: article.origin,
        source: rssSource,
        ruleData: article,
        hasLoginHeader: false,
      );

      // 发送HTTP请求（对应原项目 Line 79）
      final res = await analyzeUrl.getStrResponseAwait();

      // 检测重定向（对应原项目 Line 80）
      _checkRedirect(rssSource, res);

      // 记录调试信息（对应原项目 Line 81-82）
      Debug.log(
        sourceUrl: rssSource.sourceUrl,
        msg: '≡获取成功:${rssSource.sourceUrl}',
      );
      Debug.log(sourceUrl: rssSource.sourceUrl, msg: res.body ?? '', state: 20);

      // 创建AnalyzeRule实例（对应原项目 Line 83-88）
      final analyzeRule = AnalyzeRule(ruleData: article, source: rssSource);
      analyzeRule
          .setContent(res.body)
          .setBaseUrl(NetworkUtils.getAbsoluteURL(article.origin, article.link))
          .setRedirectUrl(res.url);

      // 提取内容
      final content = await analyzeRule.getStringAsync(ruleContent);

      state = state.copyWith(isLoadingContent: false, articleContent: content);
    } catch (e) {
      state = state.copyWith(
        isLoadingContent: false,
        error: AppI18n.tFormat('get_article_content_failed_arg', [e]),
      );
    }
  }

  /// 刷新文章列表
  Future<void> refresh() async {
    await getArticles(loadMore: false);
  }

  /// 清除状态
  void clear() {
    state = const RssState();
  }
}
