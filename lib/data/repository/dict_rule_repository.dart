/// 词典规则仓储 - 封装 DictRule 聚合的数据访问
///
/// 与其余仓储保持一致的约定：流方法 `watchXxx`、一次性方法为普通方法、
/// 不吞异常。
library;

import 'package:legava_flutter/data/app_database.dart';
import 'package:legava_flutter/data/dao/dict_rule_dao.dart';
import 'package:legava_flutter/data/entities/dict_rule.dart';

/// 词典规则仓储
class DictRuleRepository {
  DictRuleRepository({DictRuleDao? dao}) : _dao = dao ?? appDb.dictRuleDao;

  final DictRuleDao _dao;

  // ==================== 查询 ====================

  /// 全部规则
  Future<List<DictRule>> all() => _dao.all;

  /// 订阅全部规则
  Stream<List<DictRule>> watchAll() => _dao.flowAll();

  /// 已启用规则
  Future<List<DictRule>> enabled() => _dao.enabled;

  /// 按名称查询
  Future<DictRule?> findByName(String name) => _dao.getByName(name);

  // ==================== 写入 ====================

  /// 新增（支持单个 / 批量）
  Future<void> insert({DictRule? dictRule, List<DictRule>? dictRuleList}) =>
      _dao.insertDictRule(dictRule: dictRule, dictRuleList: dictRuleList);

  /// 更新（支持单个 / 批量）
  Future<void> update({DictRule? dictRule, List<DictRule>? dictRuleList}) =>
      _dao.updateDictRule(dictRule: dictRule, dictRuleList: dictRuleList);

  /// 删除（支持单个 / 批量）
  Future<void> remove({DictRule? dictRule, List<DictRule>? dictRuleList}) =>
      _dao.deleteDictRule(dictRule: dictRule, dictRuleList: dictRuleList);
}
