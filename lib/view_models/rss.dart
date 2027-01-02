/// RSS订阅服务 - 对应原 Android 项目的 model/rss/Rss.kt
///
/// 负责RSS文章获取、内容解析等功能
library;

import 'package:legava/generated/i18n_keys.dart';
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
import 'package:legava/helpers/config/app_config.dart'; // AppConfig.threadCount
import 'package:semaphore/semaphore.dart'; // LocalSemaphore（正文多页并发）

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
    int page, {
    String? key,
  }) async {
    // 创建 RuleData 实例（对应原项目 Line 40）
    final ruleData = RuleData('', null);

    // 构建请求URL（对应原项目 Rss.kt:47-56）
    //
    // baseUrl 必须传订阅源的 sourceUrl：sortUrl 可能是相对地址，
    // 订阅源规则里也常用 {{baseUrl}}。此前没传，baseUrl 为空串，
    // 请求地址拼错 → 404/空内容，表现为列表恒为空。
    final analyzeUrl = AnalyzeUrl(
      mUrl: sortUrl,
      page: page,
      // 对应上游 Rss.kt:47-56 的 `key = key`：订阅源搜索时把关键词注入 {{key}}
      key: key,
      baseUrl: rssSource.sourceUrl,
      source: rssSource,
      ruleData: ruleData,
      hasLoginHeader: false,
    );

    // 发送HTTP请求（对应原项目 Line 49）
    final res = await _getResponseWithLoginCheck(analyzeUrl, rssSource);

    // 对齐上游 Rss.kt:83：输出**实际请求地址**（带分页/搜索参数），
    // 排查分页规则时需要看到真实 URL。
    Debug.log(
      sourceUrl: rssSource.sourceUrl,
      msg: '≡获取成功:${analyzeUrl.ruleUrl}',
    );

    // 检测重定向（对应原项目 Line 50）
    checkRedirect(rssSource, res);

    // 解析XML/HTML（对应原项目 Line 51）
    return await RssParserByRule.parseXML(
      sortName: sortName,
      sortUrl: sortUrl,
      redirectUrl: res.url,
      body: res.body,
      responseCode: res.code,
      responseMessage: res.message,
      rssSource: rssSource,
      ruleData: ruleData,
    );
  }

  /// 获取RSS文章内容（对应原项目 Rss.getContentAwait Line 66-89）
  ///
  /// [rssArticle] RSS文章
  /// [ruleContent] 内容规则
  /// [rssSource] 订阅源
  /// [concurrency] 并发度（首页给出多个下一页链接时使用，上游默认 AppConfig.threadCount）
  ///
  /// 返回: 文章内容
  static Future<String> getContentAwait(
    RssArticle rssArticle,
    String ruleContent,
    RssSource rssSource, {
    int? concurrency,
  }) async {
    final effectiveConcurrency = concurrency ?? _defaultConcurrency();
    // 首页（对应上游 `getResponse(rssArticle.link, true)`）
    final firstResponse = await _getContentResponse(
      rssArticle.link,
      rssArticle,
      rssSource,
      printLog: true,
    );

    final contentList = <String>[];
    var contentData = await _analyzeContentPage(
      rssArticle,
      rssSource,
      ruleContent,
      rssArticle.link,
      firstResponse,
      printLog: true,
    );
    contentList.add(contentData.$1);

    if (contentData.$2.length == 1) {
      // 只有一个下一页链接：逐页抓取，直到没有下一页或 URL 重复（死循环防护）
      final visitedUrls = <String>{firstResponse.url};
      var nextUrl = contentData.$2.first;
      while (nextUrl.isNotEmpty && visitedUrls.add(nextUrl)) {
        final response = await _getContentResponse(
          nextUrl,
          rssArticle,
          rssSource,
          printLog: false,
        );
        contentData = await _analyzeContentPage(
          rssArticle,
          rssSource,
          ruleContent,
          nextUrl,
          response,
          printLog: false,
        );
        contentList.add(contentData.$1);
        nextUrl = contentData.$2.isEmpty ? '' : contentData.$2.first;
        Debug.log(
          sourceUrl: rssSource.sourceUrl,
          msg: '第${contentList.length}页完成',
        );
      }
      Debug.log(
        sourceUrl: rssSource.sourceUrl,
        msg: '◇正文总页数:${contentList.length}',
      );
    } else if (contentData.$2.length > 1) {
      // 首页给出多个下一页链接：并发抓取（对应上游 mapAsync(concurrency)）
      Debug.log(
        sourceUrl: rssSource.sourceUrl,
        msg: '◇并发解析正文,总页数:${contentData.$2.length}',
      );
      final limit = LocalSemaphore(
        effectiveConcurrency < 1 ? 1 : effectiveConcurrency,
      );
      final results = await Future.wait(
        contentData.$2.map((url) async {
          await limit.acquire();
          try {
            final response = await _getContentResponse(
              url,
              rssArticle,
              rssSource,
              printLog: false,
            );
            final data = await _analyzeContentPage(
              rssArticle,
              rssSource,
              ruleContent,
              url,
              response,
              getNextPageUrl: false,
              printLog: false,
            );
            return data.$1;
          } finally {
            limit.release();
          }
        }),
      );
      contentList.addAll(results.cast<String>());
    }

    return contentList.join('\n');
  }

  /// 默认并发度（对应上游 `AppConfig.threadCount`）
  ///
  /// AppConfig 未初始化时（后台 isolate / 单元测试）退回 1，
  /// 避免读配置直接抛异常把正文解析打断。
  static int _defaultConcurrency() {
    try {
      final count = AppConfig.instance.threadCount;
      return count < 1 ? 1 : count;
    } catch (_) {
      return 1;
    }
  }

  /// 抓取一页正文（对应上游 Rss.getContentResponse）
  static Future<StrResponse> _getContentResponse(
    String url,
    RssArticle rssArticle,
    RssSource rssSource, {
    bool printLog = true,
  }) async {
    final analyzeUrl = AnalyzeUrl(
      mUrl: url,
      baseUrl: rssArticle.origin,
      source: rssSource,
      ruleData: rssArticle,
      hasLoginHeader: false,
    );
    final res = await _getResponseWithLoginCheck(analyzeUrl, rssSource);
    checkRedirect(rssSource, res);
    Debug.log(
      sourceUrl: rssSource.sourceUrl,
      msg: '≡获取成功:${res.url}',
      print: printLog,
    );
    // 对应上游：只有首页把源码写进调试面板（state 20）
    if (printLog) {
      Debug.log(sourceUrl: rssSource.sourceUrl, msg: res.body ?? '', state: 20);
    }
    return res;
  }

  /// 解析一页正文并求值下一页链接（对应上游 Rss.analyzeContentPage）
  ///
  /// 返回 (正文内容, 下一页链接列表)
  static Future<(String, List<String>)> _analyzeContentPage(
    RssArticle rssArticle,
    RssSource rssSource,
    String ruleContent,
    String baseUrl,
    StrResponse response, {
    bool getNextPageUrl = true,
    bool printLog = true,
  }) async {
    final analyzeRule = AnalyzeRule(ruleData: rssArticle, source: rssSource);
    if (response.body == null || response.body!.isEmpty) {
      throw Exception(
        '${I18nFmt.errorGetWebContent(rssSource.sourceUrl)} (${response.code})',
      );
    }
    analyzeRule
        .setContent(response.body!)
        .setBaseUrl(NetworkUtils.getAbsoluteURL(rssArticle.origin, baseUrl))
        .setRedirectUrl(response.url);

    final content = await analyzeRule.getStringAsync(ruleContent);

    final nextUrlList = <String>[];
    if (getNextPageUrl &&
        rssSource.type == 0 &&
        rssArticle.type == 0 &&
        (rssSource.nextContentUrl ?? '').isNotEmpty) {
      Debug.log(
        sourceUrl: rssSource.sourceUrl,
        msg: '┌获取正文下一页链接',
        print: printLog,
      );
      final nextUrls = await analyzeRule.getStringListAsync(
        rssSource.nextContentUrl,
        isUrl: true,
      );
      if (nextUrls != null) {
        nextUrlList.addAll(nextUrls);
      }
      Debug.log(
        sourceUrl: rssSource.sourceUrl,
        msg: '└${nextUrlList.join('，')}',
        print: printLog,
      );
    }

    return (content, nextUrlList);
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
      final checked = await analyzeUrl.evalJSAsync(
        checkJs,
        result: errResponse,
      );
      if (checked is StrResponse && checked.code != 500) {
        return checked;
      }
      rethrow;
    }
  }

  /// 检测重定向（对应原项目 Rss.checkRedirect Line 94-102）
  ///
  /// 判据是**发生过 3xx 跳转**（上游 `raw.priorResponse?.isRedirect`），
  /// 而不是「最终地址 ≠ 请求地址」——后者对 URL 规范化差异（结尾斜杠、
  /// 默认端口）也会误报。Dio 的 `redirects` 就是跳转链。
  static void checkRedirect(RssSource rssSource, StrResponse response) {
    final redirects = response.dioResponse?.redirects;
    if (redirects != null && redirects.isNotEmpty) {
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
        // 与静态版一致：相对地址的 sortUrl / {{baseUrl}} 规则需要 baseUrl
        baseUrl: rssSource.sourceUrl,
        source: rssSource,
        ruleData: ruleData,
        hasLoginHeader: false,
      );

      // 发送HTTP请求（对应原项目 Line 49）
      final res = await _getResponseWithLoginCheck(analyzeUrl, rssSource);

      Debug.log(
        sourceUrl: rssSource.sourceUrl,
        msg: '≡获取成功:${analyzeUrl.ruleUrl}',
      );

      // 检测重定向（对应原项目 Line 50）
      _checkRedirect(rssSource, res);

      // 解析XML/HTML（对应原项目 Line 51）
      final (articles, nextUrl) = await RssParserByRule.parseXML(
        sortName: rssSource.sourceName,
        sortUrl: sortUrl,
        redirectUrl: res.url,
        body: res.body,
        responseCode: res.code,
        responseMessage: res.message,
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
        error: I18nFmt.getArticlesFailedArg(e),
      );
    }
  }

  /// 检测重定向（对应原项目 Rss.checkRedirect）
  void _checkRedirect(RssSource rssSource, StrResponse response) {
    // 判据同静态版：发生过 3xx 跳转
    final redirects = response.dioResponse?.redirects;
    if (redirects != null && redirects.isNotEmpty) {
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
      //
      // 与静态版一致地走登录检查：列表进正文时源若已掉登录态，
      // 不执行 loginCheckJs 就会拿到登录页 HTML，正文解析为空。
      final res = await _getResponseWithLoginCheck(analyzeUrl, rssSource);

      // 检测重定向（对应原项目 Line 80）
      _checkRedirect(rssSource, res);

      // 记录调试信息（对应原项目 Line 81-82）
      Debug.log(sourceUrl: rssSource.sourceUrl, msg: '≡获取成功:${res.url}');
      Debug.log(sourceUrl: rssSource.sourceUrl, msg: res.body ?? '', state: 20);

      // 创建AnalyzeRule实例（对应原项目 Line 83-88）
      final analyzeRule = AnalyzeRule(ruleData: article, source: rssSource);
      if (res.body == null || res.body!.isEmpty) {
        throw Exception(
          '${I18nFmt.errorGetWebContent(rssSource.sourceUrl)} (${res.code})',
        );
      }
      analyzeRule
          .setContent(res.body!)
          .setBaseUrl(NetworkUtils.getAbsoluteURL(article.origin, article.link))
          .setRedirectUrl(res.url);

      // 提取内容
      final content = await analyzeRule.getStringAsync(ruleContent);

      state = state.copyWith(isLoadingContent: false, articleContent: content);
    } catch (e) {
      state = state.copyWith(
        isLoadingContent: false,
        error: I18nFmt.getArticleContentFailedArg(e),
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
