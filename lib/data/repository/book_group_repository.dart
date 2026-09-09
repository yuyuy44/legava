/// 书籍分组仓储 - 封装 BookGroup 聚合的数据访问
///
/// 与其余仓储保持一致的约定：流方法 `watchXxx`、一次性方法为普通方法、
/// 不吞异常。
library;

import 'package:legava_flutter/data/app_database.dart';
import 'package:legava_flutter/data/dao/book_group_dao.dart';
import 'package:legava_flutter/data/entities/book_group.dart';

/// 书籍分组仓储
class BookGroupRepository {
  BookGroupRepository({BookGroupDao? dao}) : _dao = dao ?? appDb.bookGroupDao;

  final BookGroupDao _dao;

  // ==================== 一次性查询 ====================

  /// 全部分组
  Future<List<BookGroup>> all() => _dao.all;

  /// 按 ID 查询
  Future<BookGroup?> findById(int id) => _dao.getByID(id);

  /// 按名称查询
  Future<BookGroup?> findByName(String groupName) => _dao.getByName(groupName);

  /// 分组 ID 之和（原项目用于校验分组数量上限）
  Future<int> idsSum() => _dao.idsSum;

  /// 当前最大排序值
  Future<int?> maxOrder() => _dao.maxOrder;

  /// 是否还能新增分组
  Future<bool> canAddGroup() => _dao.canAddGroup;

  /// 获取分组名列表（按 ID 展开）
  Future<List<String>> getGroupNames(int id) => _dao.getGroupNames(id);

  /// 获取一个未被使用的分组 ID
  Future<int> getUnusedId() => _dao.getUnusedId();

  // ==================== 流式订阅 ====================

  /// 订阅全部分组
  Stream<List<BookGroup>> watchAll() => _dao.flowAll();

  /// 订阅可选分组
  Stream<List<BookGroup>> watchSelect() => _dao.flowSelect();

  /// 订阅需显示的分组
  Stream<List<BookGroup>> watchShow() => _dao.flowShow();

  // ==================== 写入 ====================

  /// 新增分组（支持单个 / 批量）
  Future<void> insert({
    BookGroup? bookGroup,
    List<BookGroup>? bookGroupList,
  }) =>
      _dao.insertBookGroup(
        bookGroup: bookGroup,
        bookGroupList: bookGroupList,
      );

  /// 更新分组（支持单个 / 批量）
  Future<void> update({
    BookGroup? bookGroup,
    List<BookGroup>? bookGroupList,
  }) =>
      _dao.updateBookGroup(
        bookGroup: bookGroup,
        bookGroupList: bookGroupList,
      );

  /// 删除分组（支持单个 / 批量）
  Future<void> remove({
    BookGroup? bookGroup,
    List<BookGroup>? bookGroupList,
  }) =>
      _dao.deleteBookGroup(
        bookGroup: bookGroup,
        bookGroupList: bookGroupList,
      );

  /// 启用 / 禁用分组显示
  Future<void> setEnabled(int groupId) => _dao.enableGroup(groupId);
}
