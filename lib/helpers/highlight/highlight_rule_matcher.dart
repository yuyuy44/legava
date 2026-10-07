/// 正文高亮的规则匹配
///
/// 对应原项目: help/HighlightRuleMatcher.kt
///
/// 核心语义：把正文按 [titleLength] 切成「标题段」与「正文段」，规则可分别
/// 指定作用于哪一段（[applyToTitle] / [applyToBody]），匹配到的是**文本内的
/// 字符区间**，供上层绘制时叠加样式。
library;

import 'highlight_style.dart';

/// 参与匹配的单条规则（对应原项目 HighlightRuleMatcher.Rule）
class HighlightMatchRule {
  const HighlightMatchRule({
    required this.id,
    required this.pattern,
    this.isRegex = false,
    this.style = const HighlightStyle(),
    this.timeoutMs = HighlightMatchRule.defaultTimeoutMs,
    this.applyToTitle = false,
    this.applyToBody = true,
  });

  /// 正则默认超时（毫秒）
  static const int defaultTimeoutMs = 3000;

  final int id;
  final String pattern;
  final bool isRegex;
  final HighlightStyle style;
  final int timeoutMs;
  final bool applyToTitle;
  final bool applyToBody;

  RuleMatch matchAt(int start, int end) => RuleMatch(
        start: start,
        end: end,
        ruleId: id,
        style: style,
        applyToTitle: applyToTitle,
        applyToBody: applyToBody,
      );
}

/// 一次命中（对应原项目 HighlightRuleMatcher.RuleMatch）
class RuleMatch {
  const RuleMatch({
    required this.start,
    required this.end,
    required this.ruleId,
    required this.style,
    required this.applyToTitle,
    this.applyToBody = true,
  });

  /// 命中区间起点（含）
  final int start;

  /// 命中区间终点（不含）
  final int end;

  final int ruleId;
  final HighlightStyle style;
  final bool applyToTitle;
  final bool applyToBody;
}

/// 匹配结果（对应原项目 HighlightRuleMatcher.MatchResult）
///
/// [completed] 为 false 表示被取消、超时或达到上限——**结果是残缺的**。
/// 调用方不能把残缺结果当成「全文就是这个样子」。
class MatchResult {
  const MatchResult(this.matches, this.completed);

  final List<RuleMatch> matches;

  /// 是否跑完所有规则
  final bool completed;
}

/// 规则匹配器（对应原项目 object HighlightRuleMatcher）
class HighlightRuleMatcher {
  const HighlightRuleMatcher._();

  /// 默认命中上限：防止一条宽泛规则把整章吃满
  static const int defaultMaxMatches = 10000;

  /// 按规则匹配文本，返回命中列表
  static List<RuleMatch> match(
    String text,
    List<HighlightMatchRule> rules, {
    bool Function()? shouldContinue,
    int maxMatches = defaultMaxMatches,
    int titleLength = 0,
  }) =>
      matchDetailed(
        text,
        rules,
        shouldContinue: shouldContinue,
        maxMatches: maxMatches,
        titleLength: titleLength,
      ).matches;

  /// 同上，但额外返回 [MatchResult.completed]
  static MatchResult matchDetailed(
    String text,
    List<HighlightMatchRule> rules, {
    bool Function()? shouldContinue,
    int maxMatches = defaultMaxMatches,
    int titleLength = 0,
  }) {
    final cont = shouldContinue ?? () => true;
    final limit = maxMatches < 0 ? 0 : maxMatches;
    if (text.isEmpty || rules.isEmpty || limit == 0) {
      return const MatchResult(<RuleMatch>[], true);
    }
    final titleEnd = titleLength < 0
        ? 0
        : (titleLength > text.length ? text.length : titleLength);

    final matches = <RuleMatch>[];
    for (final rule in rules) {
      if (!cont()) return MatchResult(matches, false);
      // 空 pattern 会导致 indexOf 原地打转，必须在入口拦掉
      if (rule.pattern.isEmpty ||
          (!rule.applyToTitle && !rule.applyToBody)) {
        continue;
      }
      final completed = rule.isRegex
          ? _matchRegex(text, titleEnd, rule, matches, cont, limit)
          : _matchLiteral(text, titleEnd, rule, matches, cont, limit);
      if (!completed) return MatchResult(matches, false);
    }
    return MatchResult(matches, true);
  }

  /// 逐段匹配的公共调度（对应上游两处相同的收尾逻辑）
  ///
  /// 同时作用于标题与正文时整段匹配，避免标题段与正文段交界处的命中被切断。
  static bool _bySegment(
    bool Function(int, int) matchSegment,
    int titleEnd,
    int textLength,
    bool applyToTitle,
    bool applyToBody,
  ) {
    if (applyToTitle && applyToBody) return matchSegment(0, textLength);
    if (applyToTitle && !matchSegment(0, titleEnd)) return false;
    return !applyToBody || matchSegment(titleEnd, textLength);
  }

  static bool _matchLiteral(
    String text,
    int titleEnd,
    HighlightMatchRule rule,
    List<RuleMatch> out,
    bool Function() cont,
    int maxMatches,
  ) {
    bool matchSegment(int segmentStart, int segmentEnd) {
      if (segmentStart >= segmentEnd) return true;
      final isSlice = segmentEnd < text.length;
      final input =
          isSlice ? text.substring(segmentStart, segmentEnd) : text;
      final offset = isSlice ? segmentStart : 0;
      var from = isSlice ? 0 : segmentStart;
      while (cont()) {
        final start = input.indexOf(rule.pattern, from);
        if (start < 0) return true;
        final end = start + rule.pattern.length;
        if (out.length >= maxMatches) return false;
        out.add(rule.matchAt(offset + start, offset + end));
        from = end;
      }
      return false;
    }

    return _bySegment(
      matchSegment,
      titleEnd,
      text.length,
      rule.applyToTitle,
      rule.applyToBody,
    );
  }

  static bool _matchRegex(
    String text,
    int titleEnd,
    HighlightMatchRule rule,
    List<RuleMatch> out,
    bool Function() cont,
    int maxMatches,
  ) {
    RegExp regex;
    try {
      regex = RegExp(rule.pattern);
    } catch (_) {
      // 非法正则直接跳过该规则，不影响其它规则
      return true;
    }

    final timeoutMs = rule.timeoutMs < 1 ? 1 : rule.timeoutMs;
    final sw = Stopwatch()..start();

    bool matchSegment(int segmentStart, int segmentEnd) {
      if (segmentStart >= segmentEnd) return true;
      // RegExp 只能在 String 上跑，无法像上游那样用 CharSequence 视图限定
      // 范围，因此这里必须 substring（一次 O(n) 拷贝）。
      final segment = text.substring(segmentStart, segmentEnd);
      try {
        for (final m in regex.allMatches(segment)) {
          if (!cont() || sw.elapsedMilliseconds > timeoutMs) return false;
          if (out.length >= maxMatches) return false;
          // 跳过空命中，否则零宽匹配会让结果里塞满无意义区间
          if (m.end > m.start) {
            out.add(rule.matchAt(segmentStart + m.start, segmentStart + m.end));
          }
        }
      } catch (_) {
        return false;
      }
      return true;
    }

    return _bySegment(
      matchSegment,
      titleEnd,
      text.length,
      rule.applyToTitle,
      rule.applyToBody,
    );
  }
}
