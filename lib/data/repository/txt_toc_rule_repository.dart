/// TXT 目录规则仓储 - 封装 TxtTocRule 聚合的数据访问
///
/// 与其余仓储保持一致的约定：流方法 `watchXxx`、一次性方法为普通方法、
/// 不吞异常。
library;

import 'package:legava_flutter/data/app_database.dart';
import 'package:legava_flutter/data/dao/txt_toc_rule_dao.dart';
import 'package:legava_flutter/data/entities/txt_toc_rule.dart';

/// TXT 目录规则仓储
class TxtTocRuleRepository {
  TxtTocRuleRepository({TxtTocRuleDao? dao})
    : _dao = dao ?? appDb.txtTocRuleDao;

  final TxtTocRuleDao _dao;

  // ==================== 查询 ====================

  /// 全部规则
  Future<List<TxtTocRule>> all() => _dao.all;

  /// 订阅全部规则
  Stream<List<TxtTocRule>> watchAll() => _dao.observeAll();

  /// 已启用规则
  Future<List<TxtTocRule>> enabled() => _dao.enabled;

  /// 已禁用规则
  Future<List<TxtTocRule>> disabled() => _dao.disabled;

  /// 规则总数
  Future<int> count() => _dao.count;

  /// 按 ID 查询
  Future<TxtTocRule?> findById(int id) => _dao.get(id);

  /// 当前最小排序值
  Future<int> get minOrder => _dao.minOrder;

  /// 当前最大排序值
  Future<int> get maxOrder => _dao.maxOrder;

  // ==================== 写入 ====================

  /// 新增（支持单个 / 批量）
  Future<void> insert({TxtTocRule? rule, List<TxtTocRule>? ruleList}) =>
      _dao.insertTxtTocRule(rule: rule, ruleList: ruleList);

  /// 更新（支持单个 / 批量）
  Future<void> update({TxtTocRule? rule, List<TxtTocRule>? ruleList}) =>
      _dao.updateTxtTocRule(rule: rule, ruleList: ruleList);

  /// 删除（支持单个 / 批量）
  Future<void> remove({TxtTocRule? rule, List<TxtTocRule>? ruleList}) =>
      _dao.deleteTxtTocRule(rule: rule, ruleList: ruleList);

  /// 清空默认规则
  Future<void> deleteDefault() => _dao.deleteDefault();
}
