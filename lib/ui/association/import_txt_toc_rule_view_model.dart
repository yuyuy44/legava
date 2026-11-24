/// 导入 TXT 目录规则 Notifier - 对应原项目 ImportTxtTocRuleViewModel
///
/// 功能：
/// - 从 JSON/URL 导入 TXT 目录规则
/// - 对比现有规则（新增/更新）
/// - 批量选择/取消选择
/// - 导入到数据库
library;

import 'package:legava/generated/i18n_keys.dart';
import 'package:legava/utils/app_i18n.dart';
import '../../data/app_database.dart';
import '../../data/entities/txt_toc_rule.dart';
import '../../utils/json_utils.dart';
import 'association_import_helper.dart';

import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'import_txt_toc_rule_view_model.g.dart';

/// TXT 目录规则项（包含选择状态）
class TxtTocRuleAdapter {
  final TxtTocRule rule;
  final TxtTocRule? existingRule;
  bool isSelected;

  TxtTocRuleAdapter({
    required this.rule,
    this.existingRule,
    this.isSelected = true,
  });

  bool get isNew => existingRule == null;

  /// 同 ID 且内容有变化才算「更新」
  ///
  /// 不能用 `rule != existingRule`：`TxtTocRule` 的相等性只看 id，
  /// 同 ID 的两条记录内容不同也会判成相等，更新会被当成「已存在」跳过。
  bool get isUpdate =>
      existingRule != null && !rule.hasSameImportContent(existingRule);
}

/// 导入 TXT 目录规则状态
class ImportTxtTocRuleState {
  final List<TxtTocRuleAdapter> rules;
  final String? error;
  final bool isLoading;
  final int successCount;

  const ImportTxtTocRuleState({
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

  ImportTxtTocRuleState copyWith({
    List<TxtTocRuleAdapter>? rules,
    String? error,
    bool? isLoading,
    int? successCount,
  }) {
    return ImportTxtTocRuleState(
      rules: rules ?? this.rules,
      error: error ?? this.error,
      isLoading: isLoading ?? this.isLoading,
      successCount: successCount ?? this.successCount,
    );
  }
}

/// 导入 TXT 目录规则 Notifier
@Riverpod(keepAlive: true)
class ImportTxtTocRuleViewModel extends _$ImportTxtTocRuleViewModel {
  /// 数据库（经 provider 获取，测试可 override）
  /// 见 [appDatabaseProvider]——暴露的仍是同一个 appDb 单例，行为不变。
  AppDb get _appDb => ref.read(appDatabaseProvider);
  @override
  ImportTxtTocRuleState build() => const ImportTxtTocRuleState();

  /// 导入 TXT 目录规则（从 JSON 字符串/URL/URI）
  ///
  /// 对应原项目: ImportTxtTocRuleViewModel.importSource() L71-80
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
          error: AppI18n.t('no_valid_txt_toc_rule'),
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
  /// 对应原项目: ImportTxtTocRuleViewModel.importSourceAwait() L82-105
  Future<List<TxtTocRule>> _parseJsonToRules(String jsonText) async {
    final rules = <TxtTocRule>[];

    try {
      // 尝试解析为数组
      final ruleList = JsonUtils.fromJsonList<TxtTocRule>(
        jsonText,
        (json) => TxtTocRule.fromJson(json),
      );

      if (ruleList != null && ruleList.isNotEmpty) {
        rules.addAll(ruleList);
        return rules;
      }

      // 尝试解析为单个对象
      final rule = JsonUtils.fromJson<TxtTocRule>(
        jsonText,
        (json) => TxtTocRule.fromJson(json),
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
  /// 对应原项目: ImportTxtTocRuleViewModel.comparisonSource() L120-129
  Future<void> _comparisonSource(List<TxtTocRule> newRules) async {
    final items = <TxtTocRuleAdapter>[];

    for (final rule in newRules) {
      // 查询现有规则（按 ID）
      final existingRule = await _appDb.txtTocRuleDao.get(rule.id);

      // 判断是否需要选中（新规则或内容有更新）
      final shouldSelect = !rule.hasSameImportContent(existingRule);

      items.add(
        TxtTocRuleAdapter(
          rule: rule,
          existingRule: existingRule,
          isSelected: shouldSelect,
        ),
      );
    }

    state = state.copyWith(rules: items);
  }

  /// 切换单个规则的选择状态
  void toggleSelect(int index) {
    if (index < 0 || index >= state.rules.length) return;

    final updatedRules = List<TxtTocRuleAdapter>.from(state.rules);
    updatedRules[index] = TxtTocRuleAdapter(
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
      return TxtTocRuleAdapter(
        rule: item.rule,
        existingRule: item.existingRule,
        isSelected: selectAll,
      );
    }).toList();

    state = state.copyWith(rules: updatedRules);
  }

  /// 导入选中的规则到数据库
  ///
  /// 对应原项目: ImportTxtTocRuleViewModel.importSelect() L57-69
  Future<void> importSelected() async {
    final selectedRules = <TxtTocRule>[];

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
      await _appDb.txtTocRuleDao.insertTxtTocRule(ruleList: selectedRules);

      state = state.copyWith(successCount: selectedRules.length);
    } catch (e) {
      state = state.copyWith(
        error: I18nFmt.importFailedFormat(e),
      );
    }
  }
}
