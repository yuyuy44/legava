/// 高亮规则的导入合并与重排
///
/// 对应原项目: data/dao/HighlightRuleDao.kt Line 90-125
/// （requireUniqueHighlightRuleUuids / mergeImportedHighlightRules /
///  reorderHighlightRules）
///
/// 这三个是**纯函数**，不碰数据库，因此可独立单测。导入语义的正确性全靠
/// 它们：uuid 是判定「导入的规则是否就是本地已有那条」的唯一依据。
library;

import 'package:legava/data/entities/highlight_rule.dart'; // HighlightRule, highlightRuleUuidPattern

/// 校验 uuid 合法且互不重复，否则抛 [ArgumentError]
///
/// 上游用 `UUID.fromString` 同时完成「格式校验」与「规范化」，并转小写去重。
/// 项目没有 uuid 依赖，这里用正则做等价的格式校验。
void requireUniqueHighlightRuleUuids(List<HighlightRule> rules) {
  final canonical = <String>[];
  for (final rule in rules) {
    final uuid = rule.uuid;
    if (!highlightRuleUuidPattern.hasMatch(uuid)) {
      throw ArgumentError('高亮规则 uuid 无效: $uuid');
    }
    canonical.add(uuid.toLowerCase());
  }
  if (canonical.toSet().length != canonical.length) {
    throw ArgumentError('高亮规则 uuid 重复');
  }
}

/// 把导入的规则并入本地列表（对应上游 mergeImportedHighlightRules）
///
/// 语义：
/// - uuid 相同的**覆盖**本地那条，但**保留本地的 id**（否则会变成插入，
///   进而撞上主键或产生重复行）
/// - uuid 是新的一律置 id = 0，交给数据库分配
/// - 最后**重新连续编号** order
List<HighlightRule> mergeImportedHighlightRules(
  List<HighlightRule> current,
  List<HighlightRule> imported,
) {
  requireUniqueHighlightRuleUuids(current);
  requireUniqueHighlightRuleUuids(imported);

  final importedByUuid = <String, HighlightRule>{
    for (final rule in imported) rule.uuid.toLowerCase(): rule,
  };
  final currentUuids = <String>{
    for (final rule in current) rule.uuid.toLowerCase(),
  };

  final existing = current.map((local) {
    final matched = importedByUuid[local.uuid.toLowerCase()];
    // 覆盖时保留本地 id
    return matched?.copyWith(id: local.id) ?? local.copyWith();
  });
  final added = imported
      .where((rule) => !currentUuids.contains(rule.uuid.toLowerCase()))
      .map((rule) => rule.copyWith(id: 0));

  return _reindex([...existing, ...added]);
}

/// 把选中的规则移到最前或最后（对应上游 reorderHighlightRules）
/// 其余规则保持原有相对顺序，之后整体重新编号。
List<HighlightRule> reorderHighlightRules(
  List<HighlightRule> rules,
  Set<String> selectedUuids,
  bool toTop,
) {
  final selected = <String>{
    for (final uuid in selectedUuids) uuid.toLowerCase(),
  };
  final moving = <HighlightRule>[];
  final staying = <HighlightRule>[];
  for (final rule in rules) {
    if (selected.contains(rule.uuid.toLowerCase())) {
      moving.add(rule);
    } else {
      staying.add(rule);
    }
  }
  final ordered = toTop ? [...moving, ...staying] : [...staying, ...moving];
  return _reindex(ordered);
}

/// 重新连续编号（对应上游 mapIndexed { index, rule -> rule.copy(order = index) }）
List<HighlightRule> _reindex(List<HighlightRule> rules) => [
      for (var i = 0; i < rules.length; i++) rules[i].copyWith(order: i),
    ];
