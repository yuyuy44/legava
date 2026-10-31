import 'dart:convert';

import '../data/entities/book_source.dart';
import '../data/entities/replace_rule.dart';

/// 导入书源时的「候选源」（对应原项目 `BookSourceImportCandidate`）
///
/// 同时保存原始 JSON 与应用替换规则后的结果，供导入对话框：
/// - 展示替换前后差异（`originalJson` / `replacedJson`）
/// - 决定是否允许导入（替换失败则禁止）
/// - 记录实际生效的规则（`effectiveRuleIds`）
class BookSourceImportCandidate {
  const BookSourceImportCandidate({
    required this.original,
    required this.originalJson,
    this.replaced,
    this.replacedJson,
    this.replacementError,
    this.effectiveRuleIds = const [],
  });

  final BookSource original;
  final String originalJson;
  final BookSource? replaced;
  final String? replacedJson;

  /// 替换过程的错误（正则非法、结果解析失败等）
  ///
  /// 非空时该源在「使用替换」模式下不可导入——避免导入一个半成品。
  final String? replacementError;

  /// 实际产生改动的规则 ID（按应用顺序）
  final List<int> effectiveRuleIds;

  /// 取用于导入的书源：开启替换且有替换结果时用替换后的
  BookSource source({required bool useReplacement}) =>
      useReplacement ? (replaced ?? original) : original;

  /// 是否允许导入：只有开启替换且替换失败时才禁止
  bool canImport({required bool useReplacement}) =>
      !useReplacement || replacementError == null;
}

/// 替换规则是否适用于「导入书源」场景
///
/// 对应原项目 `ReplaceRule.matchesSourceImport`：
/// - 规则必须启用且勾选了「作用域：书源」
/// - `scope` 为空表示全部适用；否则要求包含书源名或书源 URL（忽略大小写）
/// - `excludeScope` 命中则排除
bool matchesSourceImport(ReplaceRule rule, String name, String url) {
  if (!rule.isEnabled || !rule.scopeSource) return false;

  bool matchesValue(String? value) {
    if (value == null || value.isEmpty) return false;
    final v = value.toLowerCase();
    return (name.isNotEmpty && v.contains(name.toLowerCase())) ||
        (url.isNotEmpty && v.contains(url.toLowerCase()));
  }

  final scope = rule.scope;
  final included = scope == null || scope.isEmpty || matchesValue(scope);
  final excludeScope = rule.excludeScope;
  final excluded =
      excludeScope != null &&
      excludeScope.isNotEmpty &&
      matchesValue(excludeScope);
  return included && !excluded;
}

/// 对书源 JSON 文本应用一条替换规则
///
/// 对应原项目 `applySourceImportReplacement`：
/// 正则模式走正则替换，普通模式走纯文本替换。
///
/// 正则非法时返回原文（不让一条坏规则中断整批导入）。
String applySourceImportReplacement(String sourceJson, ReplaceRule rule) {
  if (rule.pattern.isEmpty) return sourceJson;
  try {
    if (rule.isRegex) {
      final re = RegExp(rule.pattern, multiLine: true);
      return sourceJson.replaceAll(re, rule.replacement);
    }
    return sourceJson.replaceAll(rule.pattern, rule.replacement);
  } catch (_) {
    // 正则语法错误：保持原样，由调用方按「无改动」处理
    return sourceJson;
  }
}

/// 准备单个候选源（对应原项目 `prepareBookSourceImportCandidate`）
///
/// [rules] 已经过筛选（自动模式传全部启用规则，手动模式传用户勾选的）。
BookSourceImportCandidate prepareBookSourceImportCandidate(
  BookSource source,
  List<ReplaceRule> rules,
) {
  final originalJson = jsonEncode(source.toJson());
  final sourceName = source.bookSourceName;
  final sourceUrl = source.bookSourceUrl;

  // 只保留「作用域含书源」且模式非空的规则，并按其 order 应用
  final matchingRules = rules
      .where((r) => r.pattern.isNotEmpty && matchesSourceImport(r, sourceName, sourceUrl))
      .toList()
    ..sort((a, b) => a.order.compareTo(b.order));

  if (matchingRules.isEmpty) {
    // 没有匹配规则：替换结果即原文
    return BookSourceImportCandidate(
      original: source,
      originalJson: originalJson,
      replaced: source,
      replacedJson: originalJson,
    );
  }

  final effectiveRuleIds = <int>[];
  var replacedJson = originalJson;
  try {
    for (final rule in matchingRules) {
      final next = applySourceImportReplacement(replacedJson, rule);
      if (next != replacedJson) effectiveRuleIds.add(rule.id);
      replacedJson = next;
    }
    final replaced = BookSource.fromJson(
      jsonDecode(replacedJson) as Map<String, dynamic>,
    );
    return BookSourceImportCandidate(
      original: source,
      originalJson: originalJson,
      replaced: replaced,
      replacedJson: replacedJson,
      effectiveRuleIds: effectiveRuleIds,
    );
  } catch (e) {
    return BookSourceImportCandidate(
      original: source,
      originalJson: originalJson,
      replacedJson: replacedJson,
      replacementError: e.toString(),
      effectiveRuleIds: effectiveRuleIds,
    );
  }
}
