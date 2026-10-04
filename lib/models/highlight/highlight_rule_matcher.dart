/// 正文高亮规则匹配（对应原项目 HighlightRuleMatcher.kt）
///
/// 纯逻辑、无平台依赖，可独立单测。上游用 DeadlineCharSequence 给正则加
/// 超时；Dart 的 RegExp 无超时机制，改为**每命中一次检查一次截止时间**，
/// 能拦住"一次匹配很久"和"命中极多"两类失控，但拦不住单次 find 内部卡死。
library;

import 'highlight_style.dart';

/// 单条要参与匹配的规则
class HighlightRuleSpec {
  final int id;
  final String pattern;
  final bool isRegex;
  final HighlightStyle style;

  /// 正则匹配的时间预算
  final int timeoutMs;
  final bool applyToTitle;
  final bool applyToBody;

  const HighlightRuleSpec({
    required this.id,
    required this.pattern,
    this.isRegex = false,
    this.style = const HighlightStyle(),
    this.timeoutMs = 3000,
    this.applyToTitle = false,
    this.applyToBody = true,
  });

  HighlightRuleMatch match(int start, int end) => HighlightRuleMatch(
        start: start,
        end: end,
        ruleId: id,
        style: style,
        applyToTitle: applyToTitle,
        applyToBody: applyToBody,
      );
}

/// 一处命中
class HighlightRuleMatch {
  final int start;
  final int end;
  final int ruleId;
  final HighlightStyle style;
  final bool applyToTitle;
  final bool applyToBody;

  const HighlightRuleMatch({
    required this.start,
    required this.end,
    required this.ruleId,
    required this.style,
    required this.applyToTitle,
    required this.applyToBody,
  });
}

/// 匹配结果。[completed] 为 false 表示被取消、超限或超时而提前中止。
class HighlightMatchResult {
  final List<HighlightRuleMatch> matches;
  final bool completed;

  const HighlightMatchResult(this.matches, {required this.completed});
}

/// 高亮规则匹配器
class HighlightRuleMatcher {
  HighlightRuleMatcher._();

  /// 默认命中上限（原项目 DEFAULT_MAX_MATCHES）
  static const defaultMaxMatches = 1000;

  static List<HighlightRuleMatch> match(
    String text,
    List<HighlightRuleSpec> rules, {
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

  static HighlightMatchResult matchDetailed(
    String text,
    List<HighlightRuleSpec> rules, {
    bool Function()? shouldContinue,
    int maxMatches = defaultMaxMatches,
    int titleLength = 0,
  }) {
    final cont = shouldContinue ?? () => true;
    final limit = maxMatches < 0 ? 0 : maxMatches;
    if (text.isEmpty || rules.isEmpty || limit == 0) {
      return const HighlightMatchResult([], completed: true);
    }
    final titleEnd = titleLength.clamp(0, text.length);
    final matches = <HighlightRuleMatch>[];
    for (final rule in rules) {
      if (!cont()) return HighlightMatchResult(matches, completed: false);
      if (rule.pattern.isEmpty) continue;
      if (!rule.applyToTitle && !rule.applyToBody) continue;
      final completed = rule.isRegex
          ? _matchRegex(text, titleEnd, rule, matches, cont, limit)
          : _matchLiteral(text, titleEnd, rule, matches, cont, limit);
      if (!completed) return HighlightMatchResult(matches, completed: false);
    }
    return HighlightMatchResult(matches, completed: true);
  }

  static bool _matchLiteral(
    String text,
    int titleEnd,
    HighlightRuleSpec rule,
    List<HighlightRuleMatch> out,
    bool Function() cont,
    int limit,
  ) {
    bool matchSegment(int segmentStart, int segmentEnd) {
      if (segmentStart >= segmentEnd) return true;
      final isSlice = segmentEnd < text.length;
      final input = isSlice ? text.substring(segmentStart, segmentEnd) : text;
      final offset = isSlice ? segmentStart : 0;
      var from = isSlice ? 0 : segmentStart;
      while (cont()) {
        final start = input.indexOf(rule.pattern, from);
        if (start < 0) return true;
        final end = start + rule.pattern.length;
        if (out.length >= limit) return false;
        out.add(rule.match(offset + start, offset + end));
        from = end;
      }
      return false;
    }

    if (rule.applyToTitle && rule.applyToBody) {
      return matchSegment(0, text.length);
    }
    if (rule.applyToTitle && !matchSegment(0, titleEnd)) return false;
    return !rule.applyToBody || matchSegment(titleEnd, text.length);
  }

  static bool _matchRegex(
    String text,
    int titleEnd,
    HighlightRuleSpec rule,
    List<HighlightRuleMatch> out,
    bool Function() cont,
    int limit,
  ) {
    final RegExp regex;
    try {
      regex = RegExp(rule.pattern);
    } catch (_) {
      // 正则非法：跳过该规则，不算中止（对应原项目 return true）
      return true;
    }
    final budgetMs = rule.timeoutMs < 1 ? 1 : rule.timeoutMs;
    final deadline = DateTime.now().millisecondsSinceEpoch + budgetMs;

    bool matchSegment(int segmentStart, int segmentEnd) {
      if (segmentStart >= segmentEnd) return true;
      final input = text.substring(segmentStart, segmentEnd);
      for (final m in regex.allMatches(input)) {
        if (!cont() || DateTime.now().millisecondsSinceEpoch > deadline) {
          return false;
        }
        if (out.length >= limit) return false;
        if (m.end > m.start) {
          out.add(rule.match(segmentStart + m.start, segmentStart + m.end));
        }
      }
      return true;
    }

    try {
      if (rule.applyToTitle && rule.applyToBody) {
        return matchSegment(0, text.length);
      }
      if (rule.applyToTitle && !matchSegment(0, titleEnd)) return false;
      return !rule.applyToBody || matchSegment(titleEnd, text.length);
    } catch (_) {
      return false;
    }
  }
}
