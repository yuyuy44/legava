/// RSS规则解析器 - 对应原 Android 项目的 model/rss/RssParserByRule.kt
///
/// 根据用户定义的规则解析RSS文章列表
library;

import '../../data/entities/rss_article.dart';
import '../../data/entities/rss_source.dart';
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
    required RssSource rssSource,
    RuleData? ruleData,
  }) async {
    final sourceUrl = rssSource.sourceUrl;
    String? nextUrl;

    if (body == null || body.isEmpty) {
      // 对齐原项目 RssParserByRule.kt Line 32-36：直接抛异常，
      // 不写控制台日志，也不在调试面板追加额外输出。
      throw Exception('获取网页内容失败: $sourceUrl');
    }

    Debug.log(sourceUrl: sourceUrl, msg: '≡获取成功:$sourceUrl');
    Debug.log(sourceUrl: sourceUrl, msg: body, state: 10);

    var ruleArticles = rssSource.ruleArticles;

    // 如果列表规则为空，使用默认解析器（对应原项目 Line 35-38）
    if (ruleArticles == null || ruleArticles.isEmpty) {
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

    if (collections.isEmpty) {
      return (<RssArticle>[], nextUrl);
    }

    // 获取下一页链接（对应原项目 Line 56-65）
    if (rssSource.ruleNextPage != null && rssSource.ruleNextPage!.isNotEmpty) {
      Debug.log(sourceUrl: sourceUrl, msg: '┌获取下一页链接');
      if (rssSource.ruleNextPage!.toUpperCase() == 'PAGE') {
        nextUrl = sortUrl;
      } else {
        nextUrl = await analyzeRule.getStringAsync(rssSource.ruleNextPage);
        if (nextUrl.isNotEmpty) {
          nextUrl = NetworkUtils.getAbsoluteURL(sortUrl, nextUrl);
        }
      }
      Debug.log(sourceUrl: sourceUrl, msg: '└$nextUrl');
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

    // 获取图片URL（对应原项目 Line 111: isUrl = true）
    rssArticle.image = await analyzeRule.getStringFromRulesAsync(
      ruleImage,
      isUrl: true,
    );
    if (log) {
      Debug.log(sourceUrl: sourceUrlForLog, msg: '┌图片');
      Debug.log(sourceUrl: sourceUrlForLog, msg: '└${rssArticle.image}');
    }

    // 获取文章链接（对应原项目 Line 113-114:
    //   rssArticle.link = NetworkUtils.getAbsoluteURL(sourceUrl, analyzeRule.getString(ruleLink))
    // ）
    final link = await analyzeRule.getStringFromRulesAsync(ruleLink);
    rssArticle.link = NetworkUtils.getAbsoluteURL(sourceUrl, link);
    if (log) {
      Debug.log(sourceUrl: sourceUrlForLog, msg: '┌链接');
      Debug.log(sourceUrl: sourceUrlForLog, msg: '└${rssArticle.link}');
    }

    // 如果标题为空，返回null（对应原项目 Line 116-118）
    if (rssArticle.title.isEmpty) {
      return null;
    }

    return rssArticle;
  }
}
