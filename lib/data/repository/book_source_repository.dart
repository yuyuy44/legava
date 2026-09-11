/// 书源仓储 - 封装 BookSource 聚合的数据访问与领域行为
///
/// ## 与 Corollary 的关系
///
/// [BookSourceDao] 提供单表 SQL；本 Repository 提供：
/// 1. **语义化命名**：`flowXxx` → `watchXxx`，让调用方按"订阅/一次性"理解而非的实现细节；
/// 2. **消除重复const的组合操作**：如「按 URL 添加书籍」需要取出已启用且配置了
///    URL 匹配模式的书源，此前入口只能拿到不含 pattern 的 [BookSourcePart]，
///    导致调用方不得不逐条再查整行。这里统一以 [bookUrlPatternSources] 提供。
///
/// 异常约定：不吞异常，交由调用方（ViewModel/UI）转成用户可见文案。
library;

import 'package:legava_flutter/data/app_database.dart';
import 'package:legava_flutter/data/dao/book_source_dao.dart';
import 'package:legava_flutter/data/entities/book_source.dart';
import 'package:legava_flutter/data/entities/book_source_part.dart';

/// 书源仓储
class BookSourceRepository {
  BookSourceRepository({BookSourceDao? dao})
    : _dao = dao ?? appDb.bookSourceDao;

  final BookSourceDao _dao;

  // ==================== 一次性查询 ====================

  /// 全部书源
  Future<List<BookSource>> all() => _dao.all;

  /// 已启用书源
  Future<List<BookSource>> allEnabled() => _dao.allEnabled;

  /// 已禁用书源
  Future<List<BookSource>> allDisabled() => _dao.allDisabled;

  /// 按 key（书源 URL）查询完整书源
  Future<BookSource?> findByKey(String key) => _dao.getBookSource(key);

  /// 按 key 查询书源精简信息（不含 rule* / jsLib 等大字段）
  Future<BookSourcePart?> findPartByKey(String key) =>
      _dao.getBookSourcePart(key);

  /// 书源是否存在
  Future<bool> exists(String key) => _dao.has(key);

  /// 书源总数
  Future<int> count() => _dao.allCount();

  /// 关键字搜索（匹配名称/分组/URL/备注）
  Future<List<BookSource>> search(String searchKey) => _dao.search(searchKey);

  /// 分组内精确搜索
  Future<List<BookSource>> groupSearch(String searchKey) =>
      _dao.groupSearch(searchKey);

  /// 按分组查询
  Future<List<BookSource>> getByGroup(String group) => _dao.getByGroup(group);

  /// 按分组查询已启用的
  Future<List<BookSource>> getEnabledByGroup(String group) =>
      _dao.getEnabledByGroup(group);

  /// 按类型查询已启用的
  Future<List<BookSource>> getEnabledByType(int type) =>
      _dao.getEnabledByType(type);

  /// 根据 baseUrl 推断可用于添加书籍的书源
  Future<BookSource?> findForAddBook(String baseUrl) =>
      _dao.getBookSourceAddBook(baseUrl);

  /// 未分组书源
  Future<List<BookSource>> noGroup() => _dao.noGroup;

  /// 全部未分组书源
  Future<List<BookSource>> allNoGroup() => _dao.allNoGroup;

  /// 已启用且开启发现的书源
  Future<List<BookSource>> allEnabledExplore() => _dao.allEnabledExplore;

  /// 已禁用但仍开启发现的书源
  Future<List<BookSource>> allDisabledExplore() => _dao.allDisabledExplore;

  /// 需要登录的书源
  Future<List<BookSource>> allLogin() => _dao.allLogin;

  /// 所有分组名
  Future<List<String>> allGroups() => _dao.allGroups();

  /// 所有已启用书源的分组名
  Future<List<String>> allEnabledGroups() => _dao.allEnabledGroups();

  /// 原始分组串（未做逗号拆分处理）
  Future<List<String>> allGroupsUnProcessed() => _dao.allGroupsUnProcessed;

  /// 已启用书源的原始分组串
  Future<List<String>> allEnabledGroupsUnProcessed() =>
      _dao.allEnabledGroupsUnProcessed;

  /// 当前最小排序值
  Future<int> get minOrder => _dao.minOrder;

  /// 当前最大排序值
  Future<int> get maxOrder => _dao.maxOrder;

  /// 是否存在重复的 customOrder
  Future<bool> hasDuplicateOrder() => _dao.hasDuplicateOrder();

  // ==================== 精简信息（Part）查询 ====================

  /// 全部精简信息
  Future<List<BookSourcePart>> allPart() => _dao.allPart;

  /// 已启用的精简信息
  Future<List<BookSourcePart>> allEnabledPart() => _dao.allEnabledPart;

  /// 已启用的文本类型精简信息
  Future<List<BookSourcePart>> allTextEnabledPart() => _dao.allTextEnabledPart;

  /// 配置了 URL 匹配模式的书源（不含 pattern 本身）
  Future<List<BookSourcePart>> hasBookUrlPattern() => _dao.hasBookUrlPattern;

  /// 已启用且配置了 URL 匹配模式的书源**含 pattern 本身**
  ///
  /// 用于「通过 URL 添加书籍」：一次查询把所有匹配所需的列取回，
  /// 匹配过程不再产生任何数据库访问（详见 DAO 上的注释）。
  Future<List<BookSourceUrlPattern>> bookUrlPatternSources() =>
      _dao.bookUrlPatternSources;

  /// 按分组取已启用书源的精简信息
  Future<List<BookSourcePart>> getEnabledPartByGroup(String group) =>
      _dao.getEnabledPartByGroup(group);

  // ==================== 流式订阅 ====================

  /// 订阅全部书源
  Stream<List<BookSourcePart>> watchAll() => _dao.flowAll();

  /// 订阅关键字搜索结果
  Stream<List<BookSourcePart>> watchSearch(String searchKey) =>
      _dao.flowSearch(searchKey);

  /// 订阅已启用书源
  Stream<List<BookSourcePart>> watchEnabled() => _dao.flowEnabled();

  /// 订阅已禁用书源
  Stream<List<BookSourcePart>> watchDisabled() => _dao.flowDisabled();

  /// 订阅开启发现的书源
  Stream<List<BookSourcePart>> watchExplore() => _dao.flowExplore();

  /// 订阅需要登录的书源
  Stream<List<BookSourcePart>> watchLogin() => _dao.flowLogin();

  /// 订阅未分组书源
  Stream<List<BookSourcePart>> watchNoGroup() => _dao.flowNoGroup();

  /// 订阅分组内搜索结果
  Stream<List<BookSourcePart>> watchGroupSearch(String searchKey) =>
      _dao.flowGroupSearch(searchKey);

  /// 订阅已启用书源的搜索结果
  Stream<List<BookSourcePart>> watchSearchEnabled(String searchKey) =>
      _dao.flowSearchEnabled(searchKey);

  /// 订阅已启用且开启发现的书源
  Stream<List<BookSourcePart>> watchEnabledExplore() =>
      _dao.flowEnabledExplore();

  /// 订阅已禁用但开启发现的书源
  Stream<List<BookSourcePart>> watchDisabledExplore() =>
      _dao.flowDisabledExplore();

  /// 订阅指定发现分组的书源
  Stream<List<BookSourcePart>> watchExploreByKey(String key) =>
      _dao.flowExploreByKey(key);

  /// 订阅发现分类下的书源
  Stream<List<BookSourcePart>> watchGroupExplore(String key) =>
      _dao.flowGroupExplore(key);

  /// 订阅分组列表
  Stream<List<String>> watchGroups() => _dao.flowGroups();

  /// 订阅已启用书源的分组列表
  Stream<List<String>> watchEnabledGroups() => _dao.flowEnabledGroups();

  /// 订阅发现相关的分组列表
  Stream<List<String>> watchExploreGroups() => _dao.flowExploreGroups();

  /// 订阅原始分组串
  Stream<List<String>> watchGroupsUnProcessed() => _dao.flowGroupsUnProcessed();

  /// 订阅已启用书源的原始分组串
  Stream<List<String>> watchEnabledGroupsUnProcessed() =>
      _dao.flowEnabledGroupsUnProcessed();

  /// 订阅发现相关的原始分组串
  Stream<List<String>> watchExploreGroupsUnProcessed() =>
      _dao.flowExploreGroupsUnProcessed();

  // ==================== 写入 ====================

  /// 新增书源（支持单个 / 批量）
  Future<void> insert({
    BookSource? bookSource,
    List<BookSource>? bookSourcesList,
  }) => _dao.insertBookSource(
    bookSource: bookSource,
    bookSourcesList: bookSourcesList,
  );

  /// 更新书源
  Future<int> update(BookSource bookSource) =>
      _dao.updateBookSource(bookSource);

  /// 删除书源（级联删除搜索结果）
  Future<void> remove(BookSource bookSource) =>
      _dao.deleteBookSource(bookSource);

  /// 按 URL 删除书源（支持单个 / 批量，级联搜索结果）
  Future<void> removeByKey({String? key, List<BookSource>? bookSourcesList}) =>
      _dao.deleteByUrl(key: key, bookSourcesList: bookSourcesList);

  /// 批量删除精简信息形式的书源
  Future<void> removeParts(List<BookSourcePart> sources) =>
      _dao.deleteBookSources(sources);

  /// 启用 / 禁用书源
  ///
  /// [bookSourceUrl] 与 [bookSourcesList] **必须至少提供一个**：两者都为 null 时
  /// 底层 DAO 既不走单条更新也不走批量更新，不会执行任何 SQL（静默 no-op），
  /// 调用方若忽略这一点会误以为操作已生效。
  Future<void> setEnabled({
    String? bookSourceUrl,
    required bool enable,
    List<BookSource>? bookSourcesList,
  }) => _dao.enable(
    bookSourceUrl: bookSourceUrl,
    enable: enable,
    bookSourcesList: bookSourcesList,
  );

  /// 启用 / 禁用书源的「发现」
  Future<void> setExploreEnabled({
    String? bookSourceUrl,
    required bool enable,
    List<BookSource>? bookSourcesList,
  }) => _dao.enableExplore(
    bookSourceUrl: bookSourceUrl,
    enable: enable,
    bookSourcesList: bookSourcesList,
  );

  /// 更新排序值
  Future<void> updateOrder({
    String? bookSourceUrl,
    int? customOrder,
    BookSource? bookSource,
    List<BookSource>? bookSourcesList,
  }) => _dao.upOrder(
    bookSourceUrl: bookSourceUrl,
    customOrder: customOrder,
    bookSource: bookSource,
    bookSourcesList: bookSourcesList,
  );

  /// 更新所属分组
  Future<void> updateGroup({
    String? bookSourceUrl,
    String? bookSourceGroup,
    List<BookSource>? bookSourcesList,
  }) => _dao.upGroup(
    bookSourceUrl: bookSourceUrl,
    bookSourceGroup: bookSourceGroup,
    bookSourcesList: bookSourcesList,
  );
}
