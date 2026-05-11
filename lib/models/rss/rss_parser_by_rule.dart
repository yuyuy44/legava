/// RSS规则解析器 - 对应原 Android 项目的 model/rss/RssParserByRule.kt
///
/// 根据用户定义的规则解析RSS文章列表
library;

import '../../data/entities/rss_article.dart';
import '../../data/entities/rss_source.dart';
import '../analyze_rule/analyze_rule_tool.dart';
import '../analyze_rule/source_rule.dart';
import 'rss_parser_default.dart';

/// RSS规则解析器
class RssParserByRule {
  /// 解析XML/HTML内容
  /// 
  /// [sortName] 分类名称
  /// [sortUrl] 分类URL
  /// [redirectUrl] 重定向URL
  /// [body] 响应内容
  /// [rssSource] RSS源配置
  /// 
  /// 返回: (文章列表, 下一页URL)
  static (List<RssArticle>, String?) parseXML({
    required String sortName,
    required String sortUrl,
    required String redirectUrl,
    required String? body,
    required RssSource rssSource,
  }) {
    final sourceUrl = rssSource.sourceUrl;
    String? nextUrl;

    if (body == null || body.isEmpty) {
      throw Exception('获取网页内容失败: $sourceUrl');
    }

    var ruleArticles = rssSource.ruleArticles;
    
    // 如果列表规则为空，使用默认解析器
    if (ruleArticles == null || ruleArticles.isEmpty) {
      return RssParserDefault.parseXML(
        sortName: sortName,
        xml: body,
        sourceUrl: sourceUrl,
      );
    }

    final articleList = <RssArticle>[];

    // 创建AnalyzeRule实例
    final analyzeRule = AnalyzeRule(source: rssSource);
    analyzeRule.setContent(body).setBaseUrl(sortUrl);
    if (redirectUrl.isNotEmpty) {
      analyzeRule.setRedirectUrl(redirectUrl);
    }

    // 检查是否需要反转列表
    var reverse = false;
    if (ruleArticles.startsWith('-')) {
      reverse = true;
      ruleArticles = ruleArticles.substring(1);
    }

    // 使用AnalyzeRule获取文章列表元素
    final collections = analyzeRule.getElements(ruleArticles);
    
    if (collections.isEmpty) {
      return (<RssArticle>[], nextUrl);
    }

    // 获取下一页链接
    if (rssSource.ruleNextPage != null && rssSource.ruleNextPage!.isNotEmpty) {
      if (rssSource.ruleNextPage!.toUpperCase() == 'PAGE') {
        nextUrl = sortUrl;
      } else {
        nextUrl = analyzeRule.getString(rssSource.ruleNextPage!);
        if (nextUrl.isNotEmpty) {
          // AnalyzeRule内部已处理URL转换
        }
      }
    }

    // 分割规则（使用AnalyzeRule的方法）
    final ruleTitle = analyzeRule.splitSourceRule(rssSource.ruleTitle);
    final rulePubDate = analyzeRule.splitSourceRule(rssSource.rulePubDate);
    final ruleDescription = analyzeRule.splitSourceRule(rssSource.ruleDescription);
    final ruleImage = analyzeRule.splitSourceRule(rssSource.ruleImage);
    final ruleLink = analyzeRule.splitSourceRule(rssSource.ruleLink);

    // 遍历每个文章项
    for (var index = 0; index < collections.length; index++) {
      final item = collections[index];
      final article = _getItem(
        sourceUrl: sourceUrl,
        item: item,
        analyzeRule: analyzeRule,
        ruleTitle: ruleTitle,
        rulePubDate: rulePubDate,
        ruleDescription: ruleDescription,
        ruleImage: ruleImage,
        ruleLink: ruleLink,
      );

      if (article != null) {
        article.sort = sortName;
        article.origin = sourceUrl;
        articleList.add(article);
      }
    }

    // 如果需要反转
    if (reverse) {
      final reversedList = articleList.reversed.toList();
      articleList.clear();
      articleList.addAll(reversedList);
    }

    return (articleList, nextUrl);
  }

  /// 获取单个文章项
  static RssArticle? _getItem({
    required String sourceUrl,
    required dynamic item,
    required AnalyzeRule analyzeRule,
    required List<SourceRule> ruleTitle,
    required List<SourceRule> rulePubDate,
    required List<SourceRule> ruleDescription,
    required List<SourceRule> ruleImage,
    required List<SourceRule> ruleLink,
  }) {
    final rssArticle = RssArticle();
    
    // 设置当前item为内容
    analyzeRule.setContent(item);

    // 获取标题
    rssArticle.title = analyzeRule.getStringFromRules(ruleTitle);

    // 获取发布时间
    rssArticle.pubDate = analyzeRule.getStringFromRules(rulePubDate);

    // 获取描述
    if (ruleDescription.isEmpty) {
      rssArticle.description = null;
    } else {
      rssArticle.description = analyzeRule.getStringFromRules(ruleDescription);
    }

    // 获取图片URL
    rssArticle.image = analyzeRule.getStringFromRules(ruleImage, isUrl: true);

    // 获取文章链接
    final link = analyzeRule.getStringFromRules(ruleLink, isUrl: true);
    rssArticle.link = link;

    // 如果标题为空，返回null
    if (rssArticle.title.isEmpty) {
      return null;
    }

    return rssArticle;
  }
}