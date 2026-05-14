/// 词典 ViewModel - 对应原 Android 项目的 DictViewModel.kt
library;

import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/dict_rule.dart';
import 'package:legado_flutter/models/debug.dart'; // Debug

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

  /// 初始化数据 - 获取所有启用的词典规则（对应原项目 Line 13-19）
  Future<void> initData() async {
    try {
      final rules = await appDb.dictRuleDao.getEnabled();
      state = state.copyWith(enabledRules: rules);
    } catch (e) {
      final msg = '获取词典规则失败\n$e';
      Debug.log(msg: msg, print: false);
    }
  }

  /// 查词（对应原项目 Line 21-34）
  Future<void> dict(DictRule dictRule, String word) async {
    state = state.copyWith(isLoading: true);

    try {
      // 调用 DictRule.search 方法（对应原项目 Line 28）
      final result = await dictRule.search(word);
      state = state.copyWith(dictResult: result, isLoading: false);
    } catch (e) {
      final errorMsg = e.toString();
      state = state.copyWith(dictResult: 'ERROR: $errorMsg', isLoading: false);
      final msg = '查词失败\n$errorMsg';
      Debug.log(msg: msg, print: false);
    }
  }
}

/// DictViewModel Provider
final dictViewModelProvider = StateNotifierProvider<DictViewModel, DictState>(
  (ref) => DictViewModel(),
);
