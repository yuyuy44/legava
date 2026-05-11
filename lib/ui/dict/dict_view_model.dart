/// 词典 ViewModel - 对应原 Android 项目的 DictViewModel.kt
library;

import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/dict_rule.dart';

/// 词典状态
class DictState {
  final List<DictRule> enabledRules;
  final String? dictResult;
  final bool isLoading;

  const DictState({
    this.enabledRules = const [],
    this.dictResult,
    this.isLoading = false,
  });

  DictState copyWith({
    List<DictRule>? enabledRules,
    String? dictResult,
    bool? isLoading,
  }) {
    return DictState(
      enabledRules: enabledRules ?? this.enabledRules,
      dictResult: dictResult ?? this.dictResult,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

/// 词典 ViewModel
class DictViewModel extends StateNotifier<DictState> {
  DictViewModel() : super(const DictState());

  /// 初始化数据 - 获取所有启用的词典规则
  Future<void> initData() async {
    try {
      final rules = await appDb.dictRuleDao.getEnabled();
      state = state.copyWith(enabledRules: rules);
    } catch (e) {
      print('获取词典规则失败: $e');
    }
  }

  /// 查词
  Future<void> dict(DictRule dictRule, String word) async {
    state = state.copyWith(isLoading: true);

    try {
      // TODO: 实现 dictRule.search(word)
      // 这需要实现 DictRule 的搜索功能
      final result = await _searchWord(dictRule, word);
      state = state.copyWith(dictResult: result, isLoading: false);
    } catch (e) {
      state = state.copyWith(
        dictResult: 'ERROR: ${e.toString()}',
        isLoading: false,
      );
    }
  }

  /// 搜索单词（TODO: 需要实现完整的搜索逻辑）
  Future<String> _searchWord(DictRule dictRule, String word) async {
    // TODO: 实现基于规则的词典搜索
    // 1. 根据 urlRule 构建请求 URL
    // 2. 发送 HTTP 请求
    // 3. 根据 showRule 解析结果
    // 4. 返回 HTML 或文本结果

    // 临时返回占位符
    await Future.delayed(const Duration(seconds: 1));
    return '<html><body><h1>$word</h1><p>词典: ${dictRule.name}</p><p>TODO: 实现搜索功能</p></body></html>';
  }
}

/// DictViewModel Provider
final dictViewModelProvider = StateNotifierProvider<DictViewModel, DictState>(
  (ref) => DictViewModel(),
);
