/// 词典 ViewModel - 对应原 Android 项目的 DictViewModel.kt
library;

import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/dict_rule.dart';
import 'package:legava/models/debug.dart';
import 'package:legava/utils/app_i18n.dart'; // Debug

import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'dict_view_model.g.dart';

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
@Riverpod()
class DictViewModel extends _$DictViewModel {

  /// 数据库（经 provider 获取，测试可 override）
  /// 见 [appDatabaseProvider]——暴露的仍是同一个 appDb 单例，行为不变。
  AppDb get _appDb => ref.read(appDatabaseProvider);
  /// family 参数：被查询的词
  ///
  /// 每个词一份独立实例与 state，查新词时不会残留上一个词的释义。
  /// autoDispose 使对话框关闭即释放。
  late final String _word;

  @override
  DictState build(String word) {
    _word = word;
    return const DictState();
  }

  /// 查询版本号，用于取消前次查询（竞态条件处理）
  int _queryVersion = 0;

  /// 初始化数据 - 获取所有启用的词典规则（对应原项目 Line 13-19）
  Future<void> initData() async {
    try {
      final rules = await _appDb.dictRuleDao.enabled;
      state = state.copyWith(enabledRules: rules);
    } catch (e) {
      final msg = AppI18n.tFormat('get_dict_rule_failed_arg', [e]);
      Debug.log(msg: msg, print: false);
    }
  }

  /// 查词（对应原项目 Line 21-34）
  Future<void> dict(DictRule dictRule) async {
    final word = _word;
    // 递增版本号，使前次查询结果失效（竞态条件处理）
    // 必须在空词校验之前递增，确保前次查询被正确取消
    final currentVersion = ++_queryVersion;

    // 空词校验
    if (word.trim().isEmpty) {
      state = state.copyWith(dictResult: null, isLoading: false);
      return;
    }

    // 必须同时清掉上一次的结果：只设 isLoading 的话，查新词期间
    // 界面仍显示**上一个词**的释义，看起来像是查错了词。
    state = state.copyWith(dictResult: null, isLoading: true);

    try {
      // 调用 DictRule.search 方法（对应原项目 Line 28）
      final result = await dictRule.search(word);

      // 版本号不匹配说明已有新查询，丢弃本次结果
      if (currentVersion != _queryVersion) return;

      state = state.copyWith(dictResult: result, isLoading: false);
    } catch (e) {
      // 版本号不匹配说明已有新查询，丢弃本次错误
      if (currentVersion != _queryVersion) return;

      final errorMsg = e.toString();
      state = state.copyWith(dictResult: 'ERROR: $errorMsg', isLoading: false);
      final msg = AppI18n.tFormat('dict_lookup_failed_arg', [errorMsg]);
      Debug.log(msg: msg, print: false);
    }
  }
}


