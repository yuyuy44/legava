/// 导入字典规则 Notifier - 对应原项目 ImportDictRuleViewModel
///
/// 功能：
/// - 从 JSON/URL 导入字典规则
/// - 对比现有规则（新增）
/// - 批量选择/取消选择
/// - 导入到数据库
library;

import 'package:legava/generated/i18n_keys.dart';
import 'package:legava/utils/app_i18n.dart';
import '../../data/app_database.dart';
import '../../data/entities/dict_rule.dart';
import '../../utils/json_utils.dart';
import 'association_import_helper.dart';

import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'import_dict_rule_view_model.g.dart';

/// 字典规则项（包含选择状态）
class DictRuleAdapter {
  final DictRule rule;
  final DictRule? existingRule;
  bool isSelected;

  DictRuleAdapter({
    required this.rule,
    this.existingRule,
    this.isSelected = true,
  });

  bool get isNew => existingRule == null;
}

/// 导入字典规则状态
class ImportDictRuleState {
  final List<DictRuleAdapter> rules;
  final String? error;
  final bool isLoading;
  final int successCount;

  const ImportDictRuleState({
    this.rules = const [],
    this.error,
    this.isLoading = false,
    this.successCount = 0,
  });

  /// 是否全选
  bool get isSelectAll {
    for (final item in rules) {
      if (!item.isSelected) {
        return false;
      }
    }
    return true;
  }

  /// 选中数量
  int get selectCount {
    var count = 0;
    for (final item in rules) {
      if (item.isSelected) {
        count++;
      }
    }
    return count;
  }

  ImportDictRuleState copyWith({
    List<DictRuleAdapter>? rules,
    String? error,
    bool? isLoading,
    int? successCount,
  }) {
    return ImportDictRuleState(
      rules: rules ?? this.rules,
      error: error ?? this.error,
      isLoading: isLoading ?? this.isLoading,
      successCount: successCount ?? this.successCount,
    );
  }
}

/// 导入字典规则 Notifier
@Riverpod(keepAlive: true)
class ImportDictRuleViewModel extends _$ImportDictRuleViewModel {
  /// 数据库（经 provider 获取，测试可 override）
  /// 见 [appDatabaseProvider]——暴露的仍是同一个 appDb 单例，行为不变。
  AppDb get _appDb => ref.read(appDatabaseProvider);
  @override
  ImportDictRuleState build() => const ImportDictRuleState();

  /// 导入字典规则（从 JSON 字符串/URL/URI）
  ///
  /// 对应原项目: ImportDictRuleViewModel.importSource() L71-80
  Future<void> import(String text) async {
    state = state.copyWith(isLoading: true);

    try {
      // 判断输入类型并处理
      String jsonText;
      final trimmedText = AssociationImportHelper.normalizeInput(text);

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

      // 解析 JSON 为规则列表
      final rules = await _parseJsonToRules(jsonText);

      if (rules.isEmpty) {
        state = state.copyWith(
          isLoading: false,
          error: AppI18n.t('no_valid_dict_rule'),
        );
        return;
      }

      // 对比现有规则
      await _comparisonSource(rules);

      state = state.copyWith(isLoading: false, successCount: rules.length);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: I18nFmt.importFailedFormat(e),
      );
    }
  }

  /// 解析 JSON 为规则列表
  ///
  /// 对应原项目: ImportDictRuleViewModel.importSourceAwait() L82-104
  Future<List<DictRule>> _parseJsonToRules(String jsonText) async {
    final rules = <DictRule>[];

    try {
      // 尝试解析为数组
      final ruleList = JsonUtils.fromJsonList<DictRule>(
        jsonText,
        (json) => DictRule.fromJson(json),
      );

      if (ruleList != null && ruleList.isNotEmpty) {
        rules.addAll(ruleList);
        return rules;
      }

      // 尝试解析为单个对象
      final rule = JsonUtils.fromJson<DictRule>(
        jsonText,
        (json) => DictRule.fromJson(json),
      );

      if (rule != null) {
        rules.add(rule);
        return rules;
      }
    } catch (e) {
      throw Exception('JSON 解析失败: $e');
    }

    throw Exception('格式不对');
  }

  /// 对比现有规则
  ///
  /// 对应原项目: ImportDictRuleViewModel.comparisonSource() L119-128
  Future<void> _comparisonSource(List<DictRule> newRules) async {
    final items = <DictRuleAdapter>[];

    for (final rule in newRules) {
      // 查询现有规则（按名称）
      final existingRule = await _appDb.dictRuleDao.getByName(rule.name);

      items.add(
        DictRuleAdapter(
          rule: rule,
          existingRule: existingRule,
          isSelected: existingRule == null, // 新规则默认选中
        ),
      );
    }

    state = state.copyWith(rules: items);
  }

  /// 切换单个规则的选择状态
  void toggleSelect(int index) {
    if (index < 0 || index >= state.rules.length) return;

    final updatedRules = List<DictRuleAdapter>.from(state.rules);
    updatedRules[index] = DictRuleAdapter(
      rule: updatedRules[index].rule,
      existingRule: updatedRules[index].existingRule,
      isSelected: !updatedRules[index].isSelected,
    );

    state = state.copyWith(rules: updatedRules);
  }

  /// 切换全选状态
  void toggleSelectAll() {
    final selectAll = !state.isSelectAll;
    final updatedRules = state.rules.map((item) {
      return DictRuleAdapter(
        rule: item.rule,
        existingRule: item.existingRule,
        isSelected: selectAll,
      );
    }).toList();

    state = state.copyWith(rules: updatedRules);
  }

  /// 导入选中的规则到数据库
  ///
  /// 对应原项目: ImportDictRuleViewModel.importSelect() L57-69
  Future<void> importSelected() async {
    final selectedRules = <DictRule>[];

    for (final item in state.rules) {
      if (item.isSelected) {
        selectedRules.add(item.rule);
      }
    }

    if (selectedRules.isEmpty) {
      state = state.copyWith(error: AppI18n.t('no_selected_rule'));
      return;
    }

    try {
      // 批量插入数据库（单事务，避免逐条 await 的 N 次事务开销）
      await _appDb.dictRuleDao.insertDictRule(dictRuleList: selectedRules);

      state = state.copyWith(successCount: selectedRules.length);
    } catch (e) {
      state = state.copyWith(
        error: I18nFmt.importFailedFormat(e),
      );
    }
  }

  /// 更新指定索引的规则（用于编辑功能）
  ///
  /// 对应原项目: ImportDictRuleDialog.onCodeSave() L179-185
  void updateRule(int index, DictRule newRule) {
    if (index < 0 || index >= state.rules.length) return;

    final rules = List<DictRuleAdapter>.from(state.rules);
    final oldAdapter = rules[index];

    // 创建新的 DictRuleAdapter，保持选择状态和现有规则信息
    rules[index] = DictRuleAdapter(
      rule: newRule,
      existingRule: oldAdapter.existingRule,
      isSelected: oldAdapter.isSelected,
    );

    state = state.copyWith(rules: rules);
  }
}
