/// RSS 收藏仓储 - 封装 RssStar 聚合的数据访问
library;

import 'package:legava_flutter/data/app_database.dart';
import 'package:legava_flutter/data/dao/rss_star_dao.dart';
import 'package:legava_flutter/data/entities/rss_star.dart';

/// RSS 收藏仓储
class RssStarRepository {
  RssStarRepository({RssStarDao? dao}) : _dao = dao ?? appDb.rssStarDao;

  final RssStarDao _dao;

  // ==================== 查询 ====================

  /// 全部收藏
  Future<List<RssStar>> all() => _dao.all;

  /// 按 源 + 链接 查询
  Future<RssStar?> find(String origin, String link) => _dao.get(origin, link);

  /// 订阅分组列表
  Stream<List<String>> watchGroups() => _dao.flowGroups();

  /// 订阅指定分组的收藏
  Stream<List<RssStar>> watchByGroup(String group) => _dao.flowByGroup(group);

  /// 订阅全部收藏
  Stream<List<RssStar>> watchAll() => _dao.liveAll();

  // ==================== 写入 ====================

  /// 新增（支持单个 / 批量）
  Future<void> insert({RssStar? star, List<RssStar>? starList}) =>
      _dao.insertRssStar(star: star, starList: starList);

  /// 更新（支持单个 / 批量）
  Future<void> update({RssStar? star, List<RssStar>? starList}) =>
      _dao.updateRssStar(star: star, starList: starList);

  /// 删除（支持按源 / 按链接 / 按分组）
  Future<void> remove({String? origin, String? link, String? group}) =>
      _dao.deleteRssStar(origin: origin, link: link, group: group);

  /// 迁移书源地址
  Future<void> updateOrigin(String origin, String oldOrigin) =>
      _dao.updateOrigin(origin, oldOrigin);

  /// 按分组删除
  Future<void> removeByGroup(String group) => _dao.deleteByGroup(group);

  /// 清空全部
  Future<void> deleteAll() => _dao.deleteAll();
}
