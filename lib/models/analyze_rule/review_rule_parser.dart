/// 段评规则解析器 - 对应原项目 model/analyzeRule/ReviewRuleParser.kt
///
/// 负责解析段评统计（summary）、段评详情（detail）与段评回复（reply）三类页面。
/// 规则执行复用项目既有 [AnalyzeUrl] / [AnalyzeRule] 基础设施，
/// 网络请求由 [ReviewService] 统一发起后调用本解析器。
library;

import 'dart:convert';

import 'package:flutter/foundation.dart' show debugPrint;

import '../../data/entities/base_source.dart';
import '../../data/entities/book.dart';
import '../../data/entities/book_chapter.dart';
import '../../data/entities/rule/review_rule.dart';
import '../../utils/network_utils.dart';
import 'analyze_rule.dart'; // AnalyzeUrl
import 'analyze_rule_tool.dart'; // AnalyzeRule

/// 段评统计结果：段落序号 -> 数量 / 数据键
class ReviewSummaryResult {
  final Map<int, int> counts;
  final Map<int, String> keys;

  const ReviewSummaryResult(this.counts, this.keys);
}

/// 段评详情页（含下一页地址）
class ReviewDetailPage {
  final List<ReviewDetailItem> items;
  final String? nextPageUrl;

  const ReviewDetailPage(this.items, this.nextPageUrl);
}

/// 单条段评/回复
class ReviewDetailItem {
  final String? id;
  final String? avatar;
  final String? name;
  final String? replyToName;
  final List<String> badges;
  final String? content;
  final String? imageUrl;
  final String? audioUrl;
  final String? time;
  final int? likeCount;
  final int? replyCount;
  final List<ReviewDetailItem> replies;

  const ReviewDetailItem({
    this.id,
    this.avatar,
    this.name,
    this.replyToName,
    this.badges = const [],
    this.content,
    this.imageUrl,
    this.audioUrl,
    this.time,
    this.likeCount,
    this.replyCount,
    this.replies = const [],
  });
}

/// 段评内容协议（JSON 包装的富内容）
class _ContentProtocol {
  final String? text;
  final String? replyToName;
  final String? imageUrl;
  final String? audioUrl;
  final String? time;
  final int? likeCount;
  final int? replyCount;

  const _ContentProtocol({
    this.text,
    this.replyToName,
    this.imageUrl,
    this.audioUrl,
    this.time,
    this.likeCount,
    this.replyCount,
  });
}

/// 段评规则解析器（对应原项目 ReviewRuleParser）
class ReviewRuleParser {
  const ReviewRuleParser._();

  /// 解析段评统计页（对应原项目 parseSummary）
  ///
  /// [body] 统计接口响应体；[rule] 段评规则；[baseUrl] 用于相对地址补全。
  static Future<ReviewSummaryResult?> parseSummary({
    required String body,
    required ReviewRule rule,
    required BaseSource source,
    required Book book,
    required BookChapter chapter,
    required String baseUrl,
  }) async {
    if (body.trim().isEmpty) return null;
    final listRule = rule.summaryListRule?.trim() ?? '';
    final indexRule = rule.summaryParagraphIndexRule?.trim() ?? '';
    if (listRule.isEmpty || indexRule.isEmpty) return null;

    // 对应上游 `AnalyzeRule(book, source).setChapter(chapter)`：
    // 段评规则常用 `{{chapter.title}}` / JS 里的 chapter 取当前章节。
    final analyzeRule = AnalyzeRule(ruleData: book, source: source)
      ..setChapter(chapter);
    analyzeRule.setContent(body, baseUrl: baseUrl);
    final loggedRules = <String>{};
    final items = await _getElementList(analyzeRule, listRule, loggedRules);
    if (items.isEmpty) return const ReviewSummaryResult({}, {});

    final counts = <int, int>{};
    final keys = <int, String>{};
    final countRule = rule.summaryCountRule?.trim() ?? '';
    final dataRule = rule.summaryParagraphDataRule?.trim() ?? '';
    final itemRule = AnalyzeRule(ruleData: book, source: source)
      ..setChapter(chapter);

    for (var index = 0; index < items.length; index++) {
      final item = items[index];
      itemRule.setContent(item, baseUrl: baseUrl);
      final indexValue = await _safeRuleString(itemRule, indexRule, loggedRules);
      final paragraphIndex = int.tryParse(indexValue ?? '') ?? (index + 1);
      final count = countRule.isEmpty
          ? 0
          : int.tryParse(
                (await _safeRuleString(
                  itemRule,
                  countRule,
                  loggedRules,
                  logMissingPath: true,
                )) ??
                '',
              ) ??
              0;
      if (paragraphIndex != 0 && count > 0) {
        counts[paragraphIndex] = count;
        keys[paragraphIndex] = (await _safeRuleString(
              itemRule,
              dataRule,
              loggedRules,
            )) ??
            indexValue ??
            paragraphIndex.toString();
      }
    }
    return ReviewSummaryResult(counts, keys);
  }

  /// 解析段评详情页（对应原项目 parseDetailPage）
  static Future<ReviewDetailPage> parseDetailPage({
    required String body,
    required ReviewRule rule,
    required String? nextPageRule,
    required String baseUrl,
    required BaseSource source,
    required Book book,
    required BookChapter chapter,
    required String paraIndex,
    required String paraData,
    required String page,
  }) async {
    final listRule = rule.detailListRule?.trim() ?? '';
    if (listRule.isEmpty) return const ReviewDetailPage([], null);

    final analyzeRule = AnalyzeRule(ruleData: book, source: source)
      ..setChapter(chapter)
      ..setLocals(_locals(paraIndex: paraIndex, paraData: paraData, page: page));
    analyzeRule.setContent(body, baseUrl: baseUrl);
    final loggedRules = <String>{};
    final items = await _getElementList(analyzeRule, listRule, loggedRules);

    String? nextPageUrl;
    final trimmedNextRule = nextPageRule?.trim() ?? '';
    if (trimmedNextRule.isNotEmpty) {
      final value =
          (await _safeRuleString(analyzeRule, trimmedNextRule, loggedRules))
              ?.trim();
      if (value != null && value.isNotEmpty) {
        nextPageUrl = AnalyzeUrl.paramPattern.hasMatch(value)
            ? value
            : NetworkUtils.getAbsoluteURL(baseUrl, value);
      }
    }

    final result = <ReviewDetailItem>[];
    for (final item in items) {
      final detail = await _parseDetailItem(
        analyzeRule,
        item,
        rule,
        baseUrl,
        isReply: false,
        loggedRules: loggedRules,
      );
      if (detail != null) result.add(detail);
    }
    return ReviewDetailPage(result, nextPageUrl);
  }

  /// 解析段评回复页（对应原项目 parseReplyPage）
  static Future<List<ReviewDetailItem>> parseReplyPage({
    required String body,
    required ReviewRule rule,
    required String baseUrl,
    required BaseSource source,
    required Book book,
    required BookChapter chapter,
    required String paraIndex,
    required String paraData,
    required String page,
  }) async {
    if (body.trim().isEmpty) {
      throw Exception('段评回复内容为空');
    }
    final listRule = rule.replyListRule?.trim() ?? '';
    if (listRule.isEmpty) return const [];

    final analyzeRule = AnalyzeRule(ruleData: book, source: source)
      ..setChapter(chapter)
      ..setLocals(_locals(paraIndex: paraIndex, paraData: paraData, page: page));
    analyzeRule.setContent(body, baseUrl: baseUrl);
    final loggedRules = <String>{};
    final items = await _getElementList(analyzeRule, listRule, loggedRules);

    final replies = <ReviewDetailItem>[];
    for (final item in items) {
      final reply = await _parseDetailItem(
        analyzeRule,
        item,
        rule,
        baseUrl,
        isReply: true,
        loggedRules: loggedRules,
      );
      if (reply != null) replies.add(reply);
    }
    if (items.isNotEmpty && replies.isEmpty) {
      throw Exception('段评回复解析为空');
    }
    return replies;
  }

  // ==================== 内部实现 ====================

  /// 段评局部变量（对应原项目 `AnalyzeRule.setLocal`）
  ///
  /// 只装在 AnalyzeRule 实例上（`{{paraIndex}}` 与 JS 变量都可见），
  /// 不写书籍变量表——原先写 `book.putVariable` 会把页码这类一次性参数
  /// 持久化进书籍，污染同一本书后续的规则求值。
  static Map<String, String> _locals({
    required String paraIndex,
    required String paraData,
    required String page,
  }) {
    return <String, String>{
      'paraIndex': paraIndex,
      'paraData': paraData,
      'page': page,
    };
  }

  static Future<ReviewDetailItem?> _parseDetailItem(
    AnalyzeRule analyzeRule,
    dynamic item,
    ReviewRule rule,
    String baseUrl, {
    required bool isReply,
    required Set<String> loggedRules,
  }) async {
    analyzeRule.setContent(item, baseUrl: baseUrl);
    final idRule = isReply ? rule.replyIdRule : rule.detailIdRule;
    final avatarRule = isReply ? rule.replyAvatarRule : rule.detailAvatarRule;
    final nameRule = isReply ? rule.replyNameRule : rule.detailNameRule;
    final badgeRule = isReply ? rule.replyBadgeRule : rule.detailBadgeRule;
    final contentRule =
        isReply ? rule.replyContentRule : rule.detailContentRule;

    final id = await _safeRuleString(analyzeRule, idRule, loggedRules);
    final avatar = await _safeRuleString(analyzeRule, avatarRule, loggedRules);
    final name = await _safeRuleString(analyzeRule, nameRule, loggedRules);
    final badges = await _safeRuleList(analyzeRule, badgeRule, loggedRules);
    final rawContent = await _safeRuleString(
      analyzeRule,
      contentRule,
      loggedRules,
      logMissingPath: true,
    );
    final protocol = _parseContentProtocol(rawContent, baseUrl);
    final content = protocol?.text ?? (protocol == null ? rawContent : '');

    final replies = <ReviewDetailItem>[];
    final replyListRule = rule.replyListRule?.trim() ?? '';
    final quoteUrl = rule.reviewQuoteUrl?.trim() ?? '';
    if (!isReply && quoteUrl.isEmpty && replyListRule.isNotEmpty) {
      final replyItems =
          await _getElementList(analyzeRule, replyListRule, loggedRules);
      for (final replyItem in replyItems) {
        final reply = await _parseDetailItem(
          analyzeRule,
          replyItem,
          rule,
          baseUrl,
          isReply: true,
          loggedRules: loggedRules,
        );
        if (reply != null) replies.add(reply);
      }
    }

    final hasContent = (name?.isNotEmpty == true) ||
        (content?.isNotEmpty == true) ||
        (protocol?.imageUrl?.isNotEmpty == true) ||
        (protocol?.audioUrl?.isNotEmpty == true);
    if (!hasContent) return null;

    return ReviewDetailItem(
      id: id,
      avatar: avatar == null ? null : NetworkUtils.getAbsoluteURL(baseUrl, avatar),
      name: name,
      replyToName: protocol?.replyToName,
      badges: badges,
      content: content,
      imageUrl: protocol?.imageUrl,
      audioUrl: protocol?.audioUrl,
      time: protocol?.time,
      likeCount: protocol?.likeCount,
      replyCount: isReply ? null : protocol?.replyCount,
      replies: replies,
    );
  }

  static Future<List<dynamic>> _getElementList(
    AnalyzeRule analyzeRule,
    String rule,
    Set<String> loggedRules,
  ) async {
    try {
      final raw = await analyzeRule.getElementsAsync(rule);
      return _normalizeList(raw);
    } catch (e) {
      _logRuleErrorOnce(loggedRules, '段评列表规则执行出错', rule, e);
      return const [];
    }
  }

  /// 归一化列表结果（对应原项目 normalizeList）
  static List<dynamic> _normalizeList(dynamic value) {
    if (value is List) {
      return value.where((e) => e != null).toList();
    }
    if (value is String) {
      final trimmed = value.trim();
      if (trimmed.startsWith('[')) {
        try {
          final decoded = jsonDecode(trimmed);
          if (decoded is List) {
            return decoded.where((e) => e != null).toList();
          }
        } catch (_) {}
      }
      return const [];
    }
    return const [];
  }

  static _ContentProtocol? _parseContentProtocol(String? raw, String baseUrl) {
    final value = raw?.trim() ?? '';
    if (!value.startsWith('{') || !value.endsWith('}')) return null;
    Map<String, dynamic>? content;
    try {
      final decoded = jsonDecode(value);
      if (decoded is Map<String, dynamic>) content = decoded;
    } catch (_) {}
    if (content == null) return null;

    String? stringValue(String key) {
      final v = content![key]?.toString().trim();
      return (v == null || v.isEmpty) ? null : v;
    }

    int? parseInt(dynamic v) {
      if (v == null) return null;
      if (v is num) return v.toInt();
      return int.tryParse(v.toString().trim()) ??
          double.tryParse(v.toString().trim())?.toInt();
    }

    final text = stringValue('text');
    final replyToName = stringValue('replyToName');
    final image = stringValue('img');
    final audio = stringValue('audio');
    final time = stringValue('time');
    final likeCount = parseInt(content['likeCount']);
    final replyCount = parseInt(content['replyCount']);
    if (text == null &&
        replyToName == null &&
        image == null &&
        audio == null &&
        time == null &&
        likeCount == null &&
        replyCount == null) {
      return null;
    }
    return _ContentProtocol(
      text: text,
      replyToName: replyToName,
      imageUrl: image == null ? null : NetworkUtils.getAbsoluteURL(baseUrl, image),
      audioUrl:
          audio == null ? null : NetworkUtils.getAbsoluteURL(baseUrl, audio),
      time: time,
      likeCount: likeCount,
      replyCount: replyCount,
    );
  }

  static Future<String?> _safeRuleString(
    AnalyzeRule analyzeRule,
    String? rule,
    Set<String> loggedRules, {
    bool logMissingPath = false,
  }) async {
    final value = rule?.trim() ?? '';
    if (value.isEmpty) return null;
    try {
      final result = await analyzeRule.getStringAsync(value);
      final trimmed = result.trim();
      return trimmed.isEmpty ? null : trimmed;
    } catch (e) {
      _logRuleErrorOnce(
        loggedRules,
        '段评规则执行出错',
        value,
        e,
        logMissingPath: logMissingPath,
      );
      return null;
    }
  }

  static Future<List<String>> _safeRuleList(
    AnalyzeRule analyzeRule,
    String? rule,
    Set<String> loggedRules,
  ) async {
    final value = rule?.trim() ?? '';
    if (value.isEmpty) return const [];
    try {
      final list = await analyzeRule.getStringListAsync(value);
      if (list != null && list.isNotEmpty) {
        return list
            .expand(splitBadgeValue)
            .where((e) => e.isNotEmpty)
            .toSet()
            .toList();
      }
    } catch (e) {
      _logRuleErrorOnce(loggedRules, '段评规则执行出错', value, e);
    }
    final single = await _safeRuleString(analyzeRule, value, loggedRules);
    return splitBadgeValue(single).toSet().toList();
  }

  /// 拆分徽章值（对应原项目 splitBadgeValue）
  static List<String> splitBadgeValue(String? value) {
    final raw = value?.trim() ?? '';
    if (raw.isEmpty) return const [];
    if (raw.startsWith('data:')) return [raw];
    if (raw.startsWith('[') && raw.endsWith(']')) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          final list = decoded
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toList();
          if (list.isNotEmpty) return list;
        }
      } catch (_) {}
    }
    String? separator;
    if (raw.contains('\n')) {
      separator = '\n';
    } else if (raw.contains('|')) {
      separator = '|';
    } else if (raw.contains(',') && _shouldSplitByComma(raw)) {
      separator = ',';
    }
    if (separator == null) return [raw];
    return raw.split(separator).map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
  }

  static bool _shouldSplitByComma(String value) {
    if (value.startsWith('data:')) return false;
    if (!value.contains('://')) return true;
    return value.contains(',http://') || value.contains(',https://');
  }

  static void _logRuleErrorOnce(
    Set<String> loggedRules,
    String message,
    String rule,
    Object error, {
    bool logMissingPath = false,
  }) {
    if (!logMissingPath && error.toString().contains('PathNotFound')) return;
    final key = '$rule\u0000${error.runtimeType}\u0000$error';
    if (loggedRules.add(key)) {
      debugPrint('$message: $rule\n$error');
    }
  }
}
