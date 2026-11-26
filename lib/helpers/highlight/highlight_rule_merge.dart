/// 高亮规则的导入合并与重排
///
/// : data/dao/HighlightRuleDao.kt Line 90-125
/// （requireUniqueHighlightRuleUuids / mergeImportedHighlightRules /
///  reorderHighlightRules）
///
/// 这三个是**纯函数**，不碰数据库，因此可独立单测。导入语义的正确性全靠
/// 它们：uuid 是判定「导入的规则是否就是本地已有那条」的唯一依据。
library;

import 'dart:convert';

import 'package:legava/data/entities/highlight_rule.dart'; // HighlightRule, HighlightRuleFile, highlightRuleUuidPattern

/// 导入状态（HighlightRuleImportStatus）
enum HighlightRuleImportStatus {
  /// 本地没有同 uuid 的规则
  newRule,

  /// 本地已有一条**完全相同**的规则，导入没有意义
  existing,

  /// 本地有同 uuid 但内容不同 —— 导入会覆盖
  update,
}

/// 导入预览项（HighlightRuleImportItem）
class HighlightRuleImportItem {
  const HighlightRuleImportItem(this.rule, this.status);

  final HighlightRule rule;
  final HighlightRuleImportStatus status;

  /// 默认是否勾选：已存在的（完全一样）不勾选，其余勾选
  bool get defaultSelected => status != HighlightRuleImportStatus.existing;
}

/// 比对导入规则与本地规则（compareImportedHighlightRules）
///
/// 判定完全相同时**忽略 id 与 order** —— 这两个是本地的存储字段，导入文件里
/// 带的往往不同，若参与比较会把"其实一样"的规则误判成需要更新。
List<HighlightRuleImportItem> compareImportedHighlightRules(
  List<HighlightRule> imported,
  List<HighlightRule> local,
) {
  final localByUuid = <String, HighlightRule>{
    for (final r in local) r.uuid.toLowerCase(): r,
  };
  return imported.map((rule) {
    final existing = localByUuid[rule.uuid.toLowerCase()];
    final status = switch (existing) {
      null => HighlightRuleImportStatus.newRule,
      _ when _sameRule(existing, rule) => HighlightRuleImportStatus.existing,
      _ => HighlightRuleImportStatus.update,
    };
    return HighlightRuleImportItem(rule, status);
  }).toList();
}

bool _sameRule(HighlightRule a, HighlightRule b) =>
    jsonEncode(a.copyWith(id: 0, order: 0).toJson()) ==
    jsonEncode(b.copyWith(id: 0, order: 0).toJson());

/// 解析导入文件
///
/// 非法内容直接抛异常，由调用方转成错误提示——导入必须"要么全成、要么明确
/// 失败"，不能默默丢掉几条。
List<HighlightRule> parseHighlightRuleFile(String text) {
  final decoded = jsonDecode(text);
  if (decoded is List) {
    // 裸数组：逐条校验必填字段并禁止 replacement，再包装成标准文件结构
    final rules = <Map<String, dynamic>>[];
    for (final item in decoded) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException('导入文件含非对象规则');
      }
      for (final key in ['pattern', 'style', 'uuid']) {
        if (item[key] is! String || (item[key] as String).isEmpty) {
          throw FormatException('规则缺少必填字段: $key');
        }
      }
      if (item.containsKey('replacement')) {
        throw const FormatException('批注规则不能含 replacement 字段');
      }
      rules.add(item);
    }
    return validateHighlightRuleFile(
      HighlightRuleFile(
        type: HighlightRuleFile.typeValue,
        rules: rules
            .map((e) => HighlightRule.fromJson(e))
            .cast<HighlightRule?>()
            .toList(),
      ),
    );
  }
  if (decoded is! Map<String, dynamic>) {
    throw const FormatException('导入文件格式错误：根节点必须是对象或数组');
  }
  // type 缺失时 HighlightRuleFile.fromJson 会补默认值，导致校验失效；
  // 这里先检查原始 JSON，确保 type 必须显式存在且正确。
  if (decoded['type'] != HighlightRuleFile.typeValue) {
    throw FormatException('不是高亮规则文件：type=${decoded['type']}');
  }
  return validateHighlightRuleFile(HighlightRuleFile.fromJson(decoded));
}

/// 校验导入文件（validateHighlightRuleFile）
List<HighlightRule> validateHighlightRuleFile(HighlightRuleFile file) {
  if (file.type != HighlightRuleFile.typeValue) {
    throw FormatException('不是高亮规则文件：type=${file.type}');
  }
  final rules = file.rules;
  if (rules == null) {
    throw const FormatException('导入文件缺少 rules');
  }

  final seen = <String>{};
  return rules.map((nullable) {
    final rule = nullable;
    if (rule == null) {
      throw const FormatException('导入文件含有空的规则');
    }
    // 与一致：uuid 规范化为小写后再去重
    final uuid = rule.uuid.toLowerCase();
    if (!highlightRuleUuidPattern.hasMatch(uuid)) {
      throw FormatException('规则 uuid 无效: ${rule.uuid}');
    }
    if (!seen.add(uuid)) {
      throw FormatException('规则 uuid 重复: $uuid');
    }
    final prepared = rule.copyWith(uuid: uuid);
    // copyWith 用的是 `??`，无法把可空字段置回 null，因此直接赋值
    if ((prepared.scope ?? '').trim().isEmpty) prepared.scope = null;
    final normalized = prepared.normalizeForRestore();
    if (!normalized.isValid()) {
      throw FormatException('规则内容无效: ${normalized.displayName}');
    }
    return normalized;
  }).toList();
}

/// 校验 uuid 合法且互不重复，否则抛 [ArgumentError]
///
/// 用 `UUID.fromString` 同时完成「格式校验」与「规范化」，并转小写去重。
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

/// 把导入的规则并入本地列表（对应mergeImportedHighlightRules）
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

/// 把选中的规则移到最前或最后（对应reorderHighlightRules）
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

/// 重新连续编号（对应mapIndexed { index, rule -> rule.copy(order = index) }）
List<HighlightRule> _reindex(List<HighlightRule> rules) => [
  for (var i = 0; i < rules.length; i++) rules[i].copyWith(order: i),
];
