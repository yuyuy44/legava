/// RSS规则解析器 - 对应原 Android 项目的 model/rss/RssParserByRule.kt
///
/// 根据用户定义的规则解析RSS文章列表
library;

import 'package:legava/generated/i18n_keys.dart';

import '../../data/entities/rss_article.dart';
import '../../data/entities/rss_source.dart';
// AppI18n
import '../../utils/network_utils.dart';
import '../analyze_rule/analyze_rule_tool.dart';
import '../analyze_rule/rule_data.dart';
import '../analyze_rule/source_rule.dart';
import '../debug.dart';
import 'rss_parser_default.dart';

/// RSS规则解析器
class RssParserByRule {
  /// 解析XML/HTML内容
  ///
  /// [sortName] 分类名称
  /// [sortUrl] 分类URL
  /// [redirectUrl] 重定向URL
  /// [body] 响应内容
  /// [rssSource] 订阅源配置
  /// [ruleData] 规则数据（对应原项目 RuleData，用于变量传递）
  ///
  /// 返回: (文章列表, 下一页URL)
  static Future<(List<RssArticle>, String?)> parseXML({
    required String sortName,
    required String sortUrl,
    required String redirectUrl,
    required String? body,
    int? responseCode,
    String? responseMessage,
    required RssSource rssSource,
    RuleData? ruleData,
  }) async {
    final sourceUrl = rssSource.sourceUrl;
    String? nextUrl;

    if (body == null || body.isEmpty) {
      // 对齐原项目 RssParserByRule.kt Line 32-36：
      // NoStackTraceException(error_get_web_content)，不写控制台日志。
      final detail = (responseCode != null && responseCode != 0)
          ? ' ($responseCode${responseMessage == null ? '' : ' $responseMessage'})'
          : '';
      throw Exception('${I18nFmt.errorGetWebContent(sourceUrl)}$detail');
    }

    // 列表源码（state 10）；「≡获取成功:<实际请求地址>」由 Rss.getArticlesAwait 输出，
    // 上游 RssParserByRule 不重复打这一行。
    Debug.log(sourceUrl: sourceUrl, msg: body, state: 10);

    var ruleArticles = rssSource.ruleArticles;

    // 如果列表规则为空，使用默认解析器（对应原项目 Line 35-38）
    //
    // 上游用 `isNullOrBlank`：纯空格/换行也走默认 XML 解析器，
    // 仅判 empty 会让这类源去跑规则解析 → 列表为空。
    if (ruleArticles == null || ruleArticles.trim().isEmpty) {
      Debug.log(sourceUrl: sourceUrl, msg: '⇒列表规则为空, 使用默认规则解析');
      return RssParserDefault.parseXML(
        sortName: sortName,
        xml: body,
        sourceUrl: sourceUrl,
      );
    }

    final articleList = <RssArticle>[];

    // 创建AnalyzeRule实例（对应原项目 Line 40-44）
    final analyzeRule = AnalyzeRule(ruleData: ruleData, source: rssSource);
    analyzeRule.setContent(body).setBaseUrl(sortUrl);
    if (redirectUrl.isNotEmpty) {
      analyzeRule.setRedirectUrl(redirectUrl);
    }

    // 检查是否需要反转列表（对应原项目 Line 46-50）
    var reverse = false;
    if (ruleArticles.startsWith('-')) {
      reverse = true;
      ruleArticles = ruleArticles.substring(1);
    }

    // 使用AnalyzeRule获取文章列表元素（对应原项目 Line 52）
    Debug.log(sourceUrl: sourceUrl, msg: '┌获取列表');
    final collections = await analyzeRule.getElementsAsync(ruleArticles);
    Debug.log(sourceUrl: sourceUrl, msg: '└列表大小:${collections.length}');

    // 获取下一页链接（对应原项目 Line 56-65）
    //
    // 上游在 getElements 之后**无条件**求值 nextPage，再走遍历；
    // 本端原来在列表为空时提前 return（nextUrl 仍是 null），
    // 于是「本页为空但有下一页」的源翻页直接中断。
    if (rssSource.ruleNextPage != null && rssSource.ruleNextPage!.isNotEmpty) {
      Debug.log(sourceUrl: sourceUrl, msg: '┌获取下一页链接');
      if (rssSource.ruleNextPage!.toUpperCase() == 'PAGE') {
        nextUrl = sortUrl;
      } else {
        // 下一页链接是 URL：只取第一个匹配，避免多命中拼成多行。
        //
        // 不能走 `isUrl: true`：上游 `getString(isUrl = true)` 在无匹配时
        // 会返回 baseUrl，最后一页的 nextUrl 就变回当前页，翻页永远停不
        // 下来（表现为不断重复加载同一页）。这里先取原始匹配，再自行拼
        // 绝对地址。
        final nextUrls = await analyzeRule.getStringListAsync(
          rssSource.ruleNextPage,
        );
        final matched = nextUrls?.firstWhere(
          (url) => url.trim().isNotEmpty,
          orElse: () => '',
        );
        nextUrl = matched ?? '';
        if (nextUrl.isNotEmpty) {
          nextUrl = NetworkUtils.getAbsoluteURL(sortUrl, nextUrl);
        }
      }
      Debug.log(sourceUrl: sourceUrl, msg: '└$nextUrl');
    }

    if (collections.isEmpty) {
      return (<RssArticle>[], nextUrl);
    }

    // 分割规则（使用AnalyzeRule的方法，对应原项目 Line 67-72）
    final ruleTitle = analyzeRule.splitSourceRule(rssSource.ruleTitle);
    final rulePubDate = analyzeRule.splitSourceRule(rssSource.rulePubDate);
    final ruleDescription = analyzeRule.splitSourceRule(
      rssSource.ruleDescription,
    );
    final ruleImage = analyzeRule.splitSourceRule(rssSource.ruleImage);
    final ruleLink = analyzeRule.splitSourceRule(rssSource.ruleLink);

    // 获取 variable（对应原项目 Line 74: val variable = ruleData.getVariable()）
    final variable = ruleData?.getAllVariablesAsJson();

    // 遍历每个文章项（对应原项目 Line 76-88）
    for (var index = 0; index < collections.length; index++) {
      final item = collections[index];
      final article = await _getItem(
        sourceUrl: sourceUrl,
        item: item,
        analyzeRule: analyzeRule,
        variable: variable,
        ruleTitle: ruleTitle,
        rulePubDate: rulePubDate,
        ruleDescription: ruleDescription,
        ruleImage: ruleImage,
        ruleLink: ruleLink,
        rssSourceType: rssSource.type,
        log: index == 0,
        sourceUrlForLog: sourceUrl,
      );

      if (article != null) {
        article.sort = sortName;
        article.origin = sourceUrl;
        articleList.add(article);
      }
    }

    // 如果需要反转（对应原项目 Line 90-93）
    if (reverse) {
      final reversedList = articleList.reversed.toList();
      articleList.clear();
      articleList.addAll(reversedList);
    }

    return (articleList, nextUrl);
  }

  /// 获取单个文章项（对应原项目 RssParserByRule.getItem）
  static Future<RssArticle?> _getItem({
    required String sourceUrl,
    required dynamic item,
    required AnalyzeRule analyzeRule,
    required String? variable,
    required int rssSourceType,
    required List<SourceRule> ruleTitle,
    required List<SourceRule> rulePubDate,
    required List<SourceRule> ruleDescription,
    required List<SourceRule> ruleImage,
    required List<SourceRule> ruleLink,
    bool log = false,
    String? sourceUrlForLog,
  }) async {
    // 创建 RssArticle 并继承 variable（对应原项目 Line 97: RssArticle(variable = variable)）
    final rssArticle = RssArticle(variable: variable);

    // 将 rssArticle 设置为 ruleData（对应原项目 Line 98: analyzeRule.setRuleData(rssArticle)）
    // 这确保 @put:/@get: 等变量规则可以正确读写当前文章的变量
    analyzeRule.setRuleData(rssArticle);

    // 设置当前item为内容（对应原项目 Line 99）
    analyzeRule.setContent(item);

    // 获取标题（对应原项目 Line 101）
    rssArticle.title = await analyzeRule.getStringFromRulesAsync(ruleTitle);
    if (log) {
      Debug.log(sourceUrl: sourceUrlForLog, msg: '┌标题');
      Debug.log(sourceUrl: sourceUrlForLog, msg: '└${rssArticle.title}');
    }

    // 获取发布时间（对应原项目 Line 103）
    rssArticle.pubDate = await analyzeRule.getStringFromRulesAsync(rulePubDate);
    if (log) {
      Debug.log(sourceUrl: sourceUrlForLog, msg: '┌时间');
      Debug.log(sourceUrl: sourceUrlForLog, msg: '└${rssArticle.pubDate}');
    }

    // 获取描述（对应原项目 Line 105-109）
    if (ruleDescription.isEmpty) {
      // 规则为空时设为null，后续会通过 ruleContent 获取内容
      rssArticle.description = null;
    } else {
      rssArticle.description = await analyzeRule.getStringFromRulesAsync(
        ruleDescription,
      );
    }
    if (log) {
      Debug.log(sourceUrl: sourceUrlForLog, msg: '┌描述');
      Debug.log(sourceUrl: sourceUrlForLog, msg: '└${rssArticle.description}');
    }

    // 获取图片URL（对齐上游 RssParserByRule.kt:121-131）
    //
    // 上游：`getString(ruleImage)`（**不带** isUrl）后按**源首页**转绝对地址，
    // 空值不赋值，并且整段包在 try/catch 里（规则写错只丢图片）。
    // 本端原来用 isUrl=true（基准变成列表页）、无 try/catch（一条规则写错
    // 会让整个订阅源列表变空）。
    Debug.log(sourceUrl: sourceUrlForLog, msg: '┌获取图片url', print: log);
    try {
      // 图片地址同样走 isUrl（上游 RssParserByRule 也传了）
      final image = await analyzeRule.getStringFromRulesAsync(
        ruleImage,
        isUrl: true,
      );
      if (image.isNotEmpty) {
        rssArticle.image = NetworkUtils.getAbsoluteURL(sourceUrl, image);
      }
      Debug.log(
        sourceUrl: sourceUrlForLog,
        msg: '└${rssArticle.image ?? ''}',
        print: log,
      );
    } catch (e) {
      Debug.log(sourceUrl: sourceUrlForLog, msg: '└$e', print: log);
    }

    // 获取文章链接（对齐上游 RssParserByRule.kt:132-134）
    //
    // 上游：`getString(ruleLink, isUrl = true)`，基准是 redirectUrl（空则 baseUrl
    // = 列表页地址），**不是**源首页。本端原来按源首页手工拼接，分类页在子路径
    // （如 /feed/cat/1）时文章链接会拼错。
    Debug.log(sourceUrl: sourceUrlForLog, msg: '┌获取文章链接', print: log);
    rssArticle.link = await analyzeRule.getStringFromRulesAsync(
      ruleLink,
      isUrl: true,
    );
    Debug.log(
      sourceUrl: sourceUrlForLog,
      msg: '└${rssArticle.link}',
      print: log,
    );

    // 对应上游 RssParserByRule.kt:135 `rssArticle.type = type`
    // （图片源/视频源 1/2，正文多页逻辑只对网页源生效）
    rssArticle.type = rssSourceType;

    // 如果标题为空，返回null（对应原项目 Line 136-138: title.isBlank()）
    if (rssArticle.title.trim().isEmpty) {
      return null;
    }

    return rssArticle;
  }
}
