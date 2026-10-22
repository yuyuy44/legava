/// 段评数据服务 - 对应原项目 api/controller/ReviewController.kt（App 内段评链路）
///
/// 负责段评统计/详情/回复三类数据的网络获取与缓存：
/// - 统计按「书籍+章节+书源+规则哈希」缓存（对应上游 ReadBookActivity 的 LRU 5 缓存）；
/// - 详情分页由调用方持有 nextPageUrl（对应上游 detailCursors 游标）；
/// - JS 单文件书源的段评函数（JsSourceReview）待 JS 单文件书源支持后接入。
library;

import '../constants/app_log.dart';
import '../data/entities/book.dart';
import '../data/entities/book_chapter.dart';
import '../data/entities/book_source.dart';
import '../models/analyze_rule/analyze_url.dart'; // AnalyzeUrl
import '../models/analyze_rule/review_rule_parser.dart';

/// 段评数据服务（单例）
class ReviewService {
  static final ReviewService _instance = ReviewService._internal();
  factory ReviewService() => _instance;
  ReviewService._internal();

  /// 统计缓存（对应上游 LinkedHashMap LRU，最大 5 条）
  final Map<String, ReviewSummaryResult> _summaryCache = {};

  /// 获取段评统计（对应上游 ReviewController.getSummary）
  ///
  /// 返回 null 表示书源未配置/未启用段评统计规则。
  Future<ReviewSummaryResult?> getSummary({
    required Book book,
    required BookSource? source,
    required BookChapter chapter,
  }) async {
    final rule = source?.ruleReview;
    if (source == null || rule == null || !rule.enabled) return null;
    final summaryUrl = rule.configuredSummaryUrl();
    if (summaryUrl == null) return null;
    // 对齐上游：三个统计规则缺一即视为未配置（不再白跑一次请求）
    if ((rule.summaryListRule ?? '').trim().isEmpty ||
        (rule.summaryParagraphIndexRule ?? '').trim().isEmpty ||
        (rule.summaryCountRule ?? '').trim().isEmpty) {
      return null;
    }

    final cacheKey = '${book.bookUrl}|${chapter.index}|${source.bookSourceUrl}|'
        '${rule.hashCode}';
    final cached = _summaryCache.remove(cacheKey);
    if (cached != null) {
      // LRU：重新插入到末尾
      _summaryCache[cacheKey] = cached;
      return cached;
    }

    try {
      final analyzeUrl = AnalyzeUrl(
        mUrl: summaryUrl,
        baseUrl: chapter.url,
        source: source,
        ruleData: book,
        chapter: chapter,
      );
      final res = await analyzeUrl.getStrResponseAwait(useWebViewParam: false);
      final body = res.body ?? '';
      final result = await ReviewRuleParser.parseSummary(
        body: body,
        rule: rule,
        source: source,
        book: book,
        chapter: chapter,
        baseUrl: res.url.isNotEmpty ? res.url : chapter.url,
      );
      if (result == null) return null;
      _putSummary(cacheKey, result);
      return result;
    } catch (e) {
      AppLog().put('段评统计加载失败', error: e);
      return null;
    }
  }

  /// 获取段评详情页（对应上游 ReviewController.getDetail）
  ///
  /// [page] 页码（从 1 开始）；[nextUrl] 非空时使用上一次返回的下一页地址。
  Future<ReviewDetailPage> getDetail({
    required Book book,
    required BookSource source,
    required BookChapter chapter,
    required int paragraphIndex,
    required String paragraphData,
    required int page,
    String? nextUrl,
  }) async {
    final rule = source.ruleReview;
    if (rule == null || !rule.enabled) {
      throw Exception('段评规则未启用');
    }
    final listRule = rule.detailListRule?.trim() ?? '';
    final contentRule = rule.detailContentRule?.trim() ?? '';
    if (listRule.isEmpty || contentRule.isEmpty) {
      throw Exception('段评详情规则不完整');
    }
    final detailUrl = nextUrl ?? (rule.reviewDetailUrl?.trim() ?? '');
    if (detailUrl.isEmpty) {
      throw Exception('段评详情地址未配置');
    }
    final nextPageRule = rule.reviewDetailNextPageUrl?.trim() ?? '';

    final analyzeUrl = AnalyzeUrl(
      mUrl: detailUrl,
      page: page,
      // 对应上游 ReviewController.getDetail 的 extraParams：
      // 段评 URL 模板里可以直接写 {{paraIndex}} / {{paraData}} / {{page}}。
      extraParams: {
        'paraIndex': paragraphIndex.toString(),
        'paraData': paragraphData,
        'page': page.toString(),
      },
      baseUrl: chapter.url,
      source: source,
      ruleData: book,
      chapter: chapter,
    );
    final res = await analyzeUrl.getStrResponseAwait(useWebViewParam: false);
    final body = res.body ?? '';
    return ReviewRuleParser.parseDetailPage(
      body: body,
      rule: rule,
      nextPageRule: nextPageRule.isEmpty ? null : nextPageRule,
      baseUrl: res.url.isNotEmpty ? res.url : chapter.url,
      source: source,
      book: book,
      chapter: chapter,
      paraIndex: paragraphIndex.toString(),
      paraData: paragraphData,
      page: page.toString(),
    );
  }

  /// 获取段评回复（对应上游 ReviewController.getReplies）
  Future<List<ReviewDetailItem>> getReplies({
    required Book book,
    required BookSource source,
    required BookChapter chapter,
    required int paragraphIndex,
    required String paragraphData,
    required String reviewId,
    required int page,
  }) async {
    final rule = source.ruleReview;
    if (rule == null || !rule.enabled) return const [];
    final replyUrl = rule.reviewQuoteUrl?.trim() ?? '';
    if (replyUrl.isEmpty) return const [];
    final replyListRule = rule.replyListRule?.trim() ?? '';
    final replyContentRule = rule.replyContentRule?.trim() ?? '';
    if (replyListRule.isEmpty || replyContentRule.isEmpty) return const [];

    final analyzeUrl = AnalyzeUrl(
      mUrl: replyUrl,
      page: page,
      // 同 getDetail：回复地址模板支持
      // {{paraIndex}} / {{paraData}} / {{reviewId}} / {{page}}
      extraParams: {
        'paraIndex': paragraphIndex.toString(),
        'paraData': paragraphData,
        'reviewId': reviewId,
        'page': page.toString(),
      },
      baseUrl: chapter.url,
      source: source,
      ruleData: book,
      chapter: chapter,
    );
    final res = await analyzeUrl.getStrResponseAwait(useWebViewParam: false);
    final body = res.body ?? '';
    if (body.trim().isEmpty) {
      throw Exception('段评回复内容为空');
    }
    return ReviewRuleParser.parseReplyPage(
      body: body,
      rule: rule,
      baseUrl: res.url.isNotEmpty ? res.url : chapter.url,
      source: source,
      book: book,
      chapter: chapter,
      paraIndex: paragraphIndex.toString(),
      paraData: paragraphData,
      page: page.toString(),
    );
  }

  /// 写入统计缓存并执行 LRU 淘汰（对应上游 size > 5 移除最久未使用）
  void _putSummary(String key, ReviewSummaryResult result) {
    if (_summaryCache.length >= 5) {
      _summaryCache.remove(_summaryCache.keys.first);
    }
    _summaryCache[key] = result;
  }

  /// 清空统计缓存（切换书籍/书源时调用）
  void clearSummaryCache() {
    _summaryCache.clear();
  }
}
