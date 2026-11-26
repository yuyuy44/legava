/// 导入替换规则 Notifier - 对应原项目 ImportReplaceRuleViewModel
///
/// 功能：
/// - 从 JSON/URL 导入替换规则
/// - 对比现有规则（新增）
/// - 批量选择/取消选择
/// - 导入到数据库
library;

import 'package:legava/generated/i18n_keys.dart';
import 'package:legava/constants/app_pattern.dart'; // AppPattern.splitGroupRegex
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/utils/string_extensions.dart'; // splitNotBlankByRegex

import '../../data/app_database.dart';
import '../../data/entities/replace_rule.dart';
import '../../helpers/config/replace_preview_config.dart';
import '../../utils/json_utils.dart';
import 'association_import_helper.dart';

import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'import_replace_rule_view_model.g.dart';

/// 替换规则项（包含选择状态）
class ReplaceRuleAdapter {
  final ReplaceRule rule;
  final ReplaceRule? existingRule;
  bool isSelected;

  ReplaceRuleAdapter({
    required this.rule,
    this.existingRule,
    this.isSelected = true,
  });

  bool get isNew => existingRule == null;
}

/// 导入替换规则状态
class ImportReplaceRuleState {
  final List<ReplaceRuleAdapter> rules;
  final String? error;
  final bool isLoading;
  final int successCount;

  const ImportReplaceRuleState({
    this.rules = const [],
    this.error,
    this.isLoading = false,
    this.successCount = 0,
  });

  ImportReplaceRuleState copyWith({
    List<ReplaceRuleAdapter>? rules,
    String? error,
    bool? isLoading,
    int? successCount,
  }) {
    return ImportReplaceRuleState(
      rules: rules ?? this.rules,
      error: error,
      isLoading: isLoading ?? this.isLoading,
      successCount: successCount ?? this.successCount,
    );
  }

  /// 是否全选
  bool get isSelectAll {
    return rules.every((item) => item.isSelected);
  }

  /// 选中数量
  int get selectCount {
    return rules.where((item) => item.isSelected).length;
  }
}

/// 导入替换规则 Notifier
@Riverpod(keepAlive: true)
class ImportReplaceRuleViewModel extends _$ImportReplaceRuleViewModel {
  /// 数据库（经 provider 获取，测试可 override）
  /// 见 [appDatabaseProvider]——暴露的仍是同一个 appDb 单例，行为不变。
  AppDb get _appDb => ref.read(appDatabaseProvider);
  @override
  ImportReplaceRuleState build() => const ImportReplaceRuleState();

  String? groupName;
  bool isAddGroup = false;

  /// 导入替换规则（从文本/URL/URI）
  ///
  /// 对应原项目: ImportReplaceRuleViewModel.import() L85-94
  Future<void> import(String text) async {
    state = state.copyWith(isLoading: true);

    try {
      final trimmedText = AssociationImportHelper.normalizeInput(text);

      // 判断输入类型并处理
      String jsonText;
      if (AssociationImportHelper.isAbsUrl(trimmedText)) {
        // URL 导入
        jsonText = await AssociationImportHelper.importFromUrl(trimmedText);
      } else if (AssociationImportHelper.isUri(trimmedText)) {
        // URI/文件导入
        jsonText = await AssociationImportHelper.importFromUri(trimmedText);
      } else {
        // 直接 JSON 字符串
        jsonText = trimmedText;
      }

      // 解析 JSON
      final rules = await _parseJsonToRules(jsonText);

      if (rules.isEmpty) {
        state = state.copyWith(
          isLoading: false,
          error: AppI18n.t('no_valid_replace_rule'),
        );
        return;
      }

      // 对比现有规则
      await _comparisonSource(rules);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: I18nFmt.importFailedFormat(e),
      );
    }
  }

  /// 解析 JSON 为替换规则列表
  ///
  /// 对应原项目: ImportReplaceRuleViewModel.importAwait() L96-115
  Future<List<ReplaceRule>> _parseJsonToRules(String jsonText) async {
    try {
      // 尝试解析为数组
      final rules = JsonUtils.fromJsonList<ReplaceRule>(
        jsonText,
        (json) => ReplaceRule.fromJson(json),
      );

      if (rules != null && rules.isNotEmpty) {
        return rules;
      }

      // 尝试解析为单个对象
      final singleRule = JsonUtils.fromJson<ReplaceRule>(
        jsonText,
        (json) => ReplaceRule.fromJson(json),
      );

      if (singleRule != null) {
        return [singleRule];
      }

      throw Exception('格式不对');
    } catch (e) {
      throw Exception('解析失败: $e');
    }
  }

  /// 对比现有规则
  ///
  /// 对应原项目: ImportReplaceRuleViewModel.comparisonSource() L130-140
  Future<void> _comparisonSource(List<ReplaceRule> newRules) async {
    final items = <ReplaceRuleAdapter>[];

    for (final rule in newRules) {
      // 使用 appDb.replaceRuleDao 符合 DAO 规范
      final existing = await _appDb.replaceRuleDao.findById(rule.id);

      items.add(
        ReplaceRuleAdapter(
          rule: rule,
          existingRule: existing,
          isSelected: existing == null, // 默认只选中新增的规则
        ),
      );
    }

    state = state.copyWith(
      isLoading: false,
      rules: items,
      successCount: items.length,
    );
  }

  /// 切换选择状态
  void toggleSelect(int index) {
    if (index < 0 || index >= state.rules.length) return;

    final rules = List<ReplaceRuleAdapter>.from(state.rules);
    rules[index] = ReplaceRuleAdapter(
      rule: rules[index].rule,
      existingRule: rules[index].existingRule,
      isSelected: !rules[index].isSelected,
    );

    state = state.copyWith(rules: rules);
  }

  /// 全选/取消全选
  void toggleSelectAll() {
    final selectAll = !state.isSelectAll;

    final rules = state.rules.map((item) {
      return ReplaceRuleAdapter(
        rule: item.rule,
        existingRule: item.existingRule,
        isSelected: selectAll,
      );
    }).toList();

    state = state.copyWith(rules: rules);
  }

  /// 导入选中的规则
  ///
  /// 对应原项目: ImportReplaceRuleViewModel.importSelect() L57-83
  Future<void> importSelected() async {
    state = state.copyWith(isLoading: true);

    try {
      final selectedRules = <ReplaceRule>[];
      // 对应原项目 `val group = groupName?.trim()`
      final group = groupName?.trim();

      for (final item in state.rules) {
        if (item.isSelected) {
          // 复制规则以避免修改原始数据
          final rule = item.rule.copyWith();

          // 应用分组配置
          //
          // 对应原项目 `ImportReplaceRuleViewModel.kt:64-75`：
          // ```kotlin
          // if (!group.isNullOrEmpty()) {
          //     if (isAddGroup) {
          //         val groups = linkedSetOf<String>()      // 插入序，Dart 的 {} 一致
          //         rule.group?.splitNotBlank(AppPattern.splitGroupRegex)
          //             ?.let { groups.addAll(it) }
          //         groups.add(group)
          //         rule.group = groups.joinToString(",")
          //     } else {
          //         rule.group = group
          //     }
          // }
          // ```
          if (group != null && group.isNotEmpty) {
            if (isAddGroup) {
              // 添加到现有分组
              final groups = <String>{};
              final current = rule.group;
              if (current != null) {
                groups.addAll(
                  current.splitNotBlankByRegex(AppPattern.splitGroupRegex),
                );
              }
              groups.add(group);
              rule.group = groups.join(',');
            } else {
              // 替换为新的分组
              rule.group = group;
            }
          }

          selectedRules.add(rule);
        }
      }

      if (selectedRules.isEmpty) {
        state = state.copyWith(
          isLoading: false,
          error: AppI18n.t('no_rule_selected'),
        );
        return;
      }

      // 批量插入数据库（单事务，避免逐条 await 的 N 次事务开销）
      await _appDb.replaceRuleDao.insertReplaceRule(
        replaceRulesList: selectedRules,
      );
      // 示例存 prefs 不入库，按实际入库 id 回写（clearMissing 保持 false）
      await ReplacePreviewConfig.saveImportedSamples(
        selectedRules,
        selectedRules.map((r) => r.id).toList(),
      );

      state = state.copyWith(
        isLoading: false,
        successCount: selectedRules.length,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: I18nFmt.importFailedFormat(e),
      );
    }
  }

  /// 更新指定索引的规则（用于编辑功能）
  ///
  /// 对应原项目: ImportReplaceRuleDialog.onCodeSave() L184-190
  void updateRule(int index, ReplaceRule newRule) {
    if (index < 0 || index >= state.rules.length) return;

    final rules = List<ReplaceRuleAdapter>.from(state.rules);
    final oldAdapter = rules[index];

    // 创建新的 ReplaceRuleAdapter，保持选择状态和现有规则信息
    rules[index] = ReplaceRuleAdapter(
      rule: newRule,
      existingRule: oldAdapter.existingRule,
      isSelected: oldAdapter.isSelected,
    );

    state = state.copyWith(rules: rules);
  }

  /// 清除状态
  void clear() {
    state = const ImportReplaceRuleState();
  }
}
