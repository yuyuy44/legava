/// RSS 书源仓储 - 封装 RssSource 聚合的数据访问与领域行为
///
/// 与 [BookSourceRepository] 保持一致的约定：
/// - 流方法统一命名为 `watchXxx`（对应 DAO 的 `flowXxx`）；
/// - 一次性取全部的方法为普通方法（如 [all]、[allGroups]），而非 getter，
///   便于在调用方注入 mock 时统一覆盖；
/// - 不吞异常，交由调用方转成用户可见文案。
library;

import 'package:legava_flutter/data/app_database.dart';
import 'package:legava_flutter/data/dao/rss_source_dao.dart';
import 'package:legava_flutter/data/entities/rss_source.dart';

/// RSS 书源仓储
class RssSourceRepository {
  RssSourceRepository({RssSourceDao? dao}) : _dao = dao ?? appDb.rssSourceDao;

  final RssSourceDao _dao;

  // ==================== 一次性查询 ====================

  /// 全部 RSS 书源
  Future<List<RssSource>> all() => _dao.all;

  /// 按 sourceUrl 查询
  Future<RssSource?> findByKey(String key) => _dao.getByKey(key);

  /// 批量按 sourceUrl 查询
  Future<List<RssSource>> findByKeys(List<String> sourceUrls) =>
      _dao.getRssSources(sourceUrls);

  /// 是否存在
  Future<bool> exists(String key) => _dao.has(key);

  /// 书源总数
  Future<int> count() => _dao.size;

  /// 关键字搜索
  Future<List<RssSource>> search(String key) => _dao.search(key);

  /// 按分组查询
  Future<List<RssSource>> getByGroup(String group) => _dao.getByGroup(group);

  /// 未分组书源
  Future<List<RssSource>> noGroup() => _dao.noGroup;

  /// 所有分组名
  Future<List<String>> allGroups() => _dao.allGroups();

  /// 原始分组串（未做逗号拆分处理）
  Future<List<String>> allGroupsUnProcessed() => _dao.allGroupsUnProcessed;

  /// 当前最小排序值
  Future<int> get minOrder => _dao.minOrder;

  /// 当前最大排序值
  Future<int> get maxOrder => _dao.maxOrder;

  // ==================== 流式订阅 ====================

  /// 订阅全部
  Stream<List<RssSource>> watchAll() => _dao.flowAll();

  /// 订阅关键字搜索结果
  Stream<List<RssSource>> watchSearch(String key) => _dao.flowSearch(key);

  /// 订阅分组内搜索结果
  Stream<List<RssSource>> watchGroupSearch(String key) =>
      _dao.flowGroupSearch(key);

  /// 订阅已启用
  Stream<List<RssSource>> watchEnabled() => _dao.flowEnabled();

  /// 订阅已禁用
  Stream<List<RssSource>> watchDisabled() => _dao.flowDisabled();

  /// 订阅需要登录的
  Stream<List<RssSource>> watchLogin() => _dao.flowLogin();

  /// 订阅未分组
  Stream<List<RssSource>> watchNoGroup() => _dao.flowNoGroup();

  /// 订阅已启用书源的搜索结果
  Stream<List<RssSource>> watchEnabledSearch(String searchKey) =>
      _dao.flowEnabledSearch(searchKey);

  /// 订阅已启用书源按分组过滤
  Stream<List<RssSource>> watchEnabledByGroup(String searchKey) =>
      _dao.flowEnabledByGroup(searchKey);

  /// 订阅分组列表
  Stream<List<String>> watchGroups() => _dao.flowGroups();

  /// 订阅已启用书源的分组列表
  Stream<List<String>> watchEnabledGroups() => _dao.flowEnabledGroups();

  /// 订阅原始分组串
  Stream<List<String>> watchGroupsUnProcessed() => _dao.flowGroupsUnProcessed();

  /// 订阅已启用书源的原始分组串
  Stream<List<String>> watchEnabledGroupsUnProcessed() =>
      _dao.flowEnabledGroupsUnProcessed();

  // ==================== 写入 ====================

  /// 新增（支持单个 / 批量）
  Future<void> insert({
    RssSource? rssSource,
    List<RssSource>? rssSourcesList,
  }) => _dao.insertRssSource(
    rssSource: rssSource,
    rssSourcesList: rssSourcesList,
  );

  /// 更新（支持单个 / 批量）
  Future<void> update({
    RssSource? rssSource,
    List<RssSource>? rssSourcesList,
  }) => _dao.updateRssSource(
    rssSource: rssSource,
    rssSourcesList: rssSourcesList,
  );

  /// 删除（支持按实体 / 按 URL / 批量）
  Future<void> remove({
    RssSource? rssSource,
    String? url,
    List<RssSource>? rssSourcesList,
  }) => _dao.deleteRssSource(
    rssSource: rssSource,
    url: url,
    rssSourcesList: rssSourcesList,
  );

  /// 清空默认书源
  Future<void> deleteDefault() => _dao.deleteDefault();

  /// 启用 / 禁用
  Future<void> setEnabled({
    String? sourceUrl,
    required bool enable,
    List<RssSource>? rssSourcesList,
  }) => _dao.enableRssSource(
    sourceUrl: sourceUrl,
    enable: enable,
    rssSourcesList: rssSourcesList,
  );

  /// 更新排序值
  Future<void> updateOrder({
    String? sourceUrl,
    int? customOrder,
    RssSource? rssSource,
    List<RssSource>? rssSourcesList,
  }) => _dao.upOrderRssSource(
    sourceUrl: sourceUrl,
    customOrder: customOrder,
    rssSource: rssSource,
    rssSourcesList: rssSourcesList,
  );

  /// 更新所属分组
  Future<void> updateGroup({
    String? sourceUrl,
    String? sourceGroup,
    List<RssSource>? rssSourcesList,
  }) => _dao.upGroupRssSource(
    sourceUrl: sourceUrl,
    sourceGroup: sourceGroup,
    rssSourcesList: rssSourcesList,
  );
}
