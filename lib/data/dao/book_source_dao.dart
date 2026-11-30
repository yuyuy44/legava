/// BookSourceDao - 使用 Drift ORM 实现
///
/// 对应原项目的 BookSourceDao.kt
library;

import 'dart:convert'; // JSON 序列化/反序列化

import 'package:legava/models/debug.dart'; // Debug

import 'package:drift/drift.dart';

import '../../constants/app_const.dart'; // AppConst（校验状态 cache 前缀）
import '../../constants/app_pattern.dart'; // AppPattern
import '../../utils/string_extensions.dart'; // cnCompare（中文拼音排序）
import '../app_database_schema.dart';
import 'cache_dao.dart'; // CacheDao（删除书源时级联清校验状态）
import '../entities/book_source.dart' as bs;
import '../entities/book_source_part.dart'; // BookSourcePart
import '../entities/rule/book_info_rule.dart';
import '../entities/rule/content_rule.dart';
// 导入 Rule 类用于解析
import '../entities/rule/explore_rule.dart';
import '../entities/rule/review_rule.dart';
import '../entities/rule/search_rule.dart';
import '../entities/rule/toc_rule.dart';
import 'search_book_dao.dart'; // SearchBookDao（级联删除用）

part 'book_source_dao.g.dart';

/// 书源的 URL 匹配模式精简信息
///
/// 只携带「通过 URL 添加书籍」所需的最小字段，避免为了读一个正则
/// 而把整行书源（含 rule*、jsLib 等大字段）取出来。
class BookSourceUrlPattern {
  /// 书源 URL
  final String bookSourceUrl;

  /// 书源名称
  final String bookSourceName;

  /// 书籍 URL 匹配正则，可能为 null
  final String? bookUrlPattern;

  const BookSourceUrlPattern({
    required this.bookSourceUrl,
    required this.bookSourceName,
    this.bookUrlPattern,
  });
}

/// BookSourceDao 使用 Drift 实现
@DriftAccessor(tables: [BookSources])
class BookSourceDao extends DatabaseAccessor<AppDatabase>
    with _$BookSourceDaoMixin {
  BookSourceDao(super.db);

  // ==================== 核心查询方法 ====================

  /// 获取所有书源（按自定义排序）（对应原项目 val all）
  ///
  /// 对应原项目 BookSourceDao.kt Line 198:
  /// @get:Query("select * from book_sources order by customOrder asc")
  /// val all: List< BookSource >
  Future<List<bs.BookSource>> get all async {
    // 对应原项目 BookSourceDao.kt Line 197-198
    // select * from book_sources order by customOrder asc
    final rows = await (select(
      bookSources,
    )..orderBy([(t) => OrderingTerm.asc(t.customOrder)])).get();
    return rows.map((row) => _mapToBookSource(row)).toList();
  }

  /// 获取所有启用的书源
  ///对应原项目 BookSourceDao.kt - val allEnabled:List< BookSource >
  Future<List<bs.BookSource>> get allEnabled async {
    final rows =
        await (select(bookSources)
              ..where((t) => t.enabled.equals(1))
              ..orderBy([(t) => OrderingTerm.asc(t.customOrder)]))
            .get();
    return rows.map((row) => _mapToBookSource(row)).toList();
  }

  /// 获取所有禁用的书源
  ///对应原项目 BookSourceDao.kt - val allDisabled:List< BookSource >
  Future<List<bs.BookSource>> get allDisabled async {
    final rows =
        await (select(bookSources)
              ..where((t) => t.enabled.equals(0))
              ..orderBy([(t) => OrderingTerm.asc(t.customOrder)]))
            .get();
    return rows.map((row) => _mapToBookSource(row)).toList();
  }

  /// 根据 URL 获取书源（对应原项目 getBookSource）
  Future<bs.BookSource?> getBookSource(String key) async {
    // 对应原项目 BookSourceDao.kt Line 246-247
    // select * from book_sources where bookSourceUrl = :key
    final row =
        await (select(bookSources)
              ..where((t) => t.bookSourceUrl.equals(key))
              ..limit(1))
            .getSingleOrNull();
    return row != null ? _mapToBookSource(row) : null;
  }

  /// 按 URL 列表批量获取书源（对应原项目 `getBookSources` 的 chunk 批量查询）
  ///
  /// 循环里逐个 [getBookSource] 是 N 次查询；一次 `IN (...)` 就能取完。
  /// 调用方需自行处理「列表里有但库里已删」的情况（返回值可能少于入参）。
  Future<List<bs.BookSource>> getBookSources(List<String> urls) async {
    if (urls.isEmpty) return [];
    final rows = await (select(
      bookSources,
    )..where((t) => t.bookSourceUrl.isIn(urls))).get();
    return rows.map(_mapToBookSource).toList();
  }

  /// book_sources_part 视图的 SELECT 片段（对应上游 BookSourcePart.kt 的
  /// BOOK_SOURCE_PART_VIEW）——LEFT JOIN 校验状态表补齐 7 个字段。
  static const String _partSelect =
      'SELECT b.book_source_url, b.book_source_name, b.book_source_group, '
      'b.custom_order, b.enabled, b.enabled_explore, '
      "CASE WHEN b.login_url IS NOT NULL AND TRIM(b.login_url) <> '' THEN 1 ELSE 0 END AS hasLoginUrl, "
      'b.last_update_time, b.respond_time, b.weight, '
      "CASE WHEN b.explore_url IS NOT NULL AND TRIM(b.explore_url) <> '' THEN 1 ELSE 0 END AS hasExploreUrl, "
      "CASE WHEN b.main_js IS NOT NULL AND TRIM(b.main_js) <> '' THEN 1 ELSE 0 END AS hasJs, "
      'b.event_listener, b.book_source_type, '
      "COALESCE(c.status, 'NEEDS_CHECK') AS check_status, "
      "COALESCE(c.revision, '') AS check_revision, "
      "COALESCE(c.source_revision, '') AS source_revision, "
      'COALESCE(c.checked_at, 0) AS checked_at, '
      "COALESCE(c.detail, '') AS check_detail "
      'FROM book_sources b LEFT JOIN book_source_check_states c '
      'ON b.book_source_url = c.book_source_url ';

  /// 从 customSelect 行映射 BookSourcePart（含校验状态列）
  static BookSourcePart _partFromRow(QueryRow row) => BookSourcePart(
    bookSourceUrl: row.read<String>('book_source_url'),
    bookSourceName: row.read<String>('book_source_name'),
    bookSourceGroup: row.read<String?>('book_source_group'),
    customOrder: row.read<int>('custom_order'),
    enabled: row.read<int>('enabled') == 1,
    enabledExplore: row.read<int>('enabled_explore') == 1,
    hasLoginUrl: row.read<int>('hasLoginUrl') == 1,
    lastUpdateTime: row.read<int>('last_update_time'),
    respondTime: row.read<int>('respond_time'),
    weight: row.read<int>('weight'),
    hasExploreUrl: row.read<int>('hasExploreUrl') == 1,
    hasJs: row.read<int>('hasJs') == 1,
    eventListener: row.read<int>('event_listener') == 1,
    bookSourceType: row.read<int>('book_source_type'),
    checkStatus: row.read<String>('check_status'),
    checkRevision: row.read<String>('check_revision'),
    sourceRevision: row.read<String>('source_revision'),
    checkedAt: row.read<int>('checked_at'),
    checkDetail: row.read<String>('check_detail'),
  );

  /// 获取书源部分信息（对应原项目 getBookSourcePart）
  Future<BookSourcePart?> getBookSourcePart(String key) async {
    // 对应原项目 BookSourceDao.kt Line 249-250
    // select * from book_sources_part where bookSourceUrl = :key
    // 使用自定义 SQL 查询，因为 Drift 视图生成有问题
    // 注意：Drift 将驼峰命名转换为下划线命名，所以 bookSourceUrl -> book_source_url
    final query = customSelect(
      '$_partSelect WHERE b.book_source_url = ? LIMIT 1',
      variables: [Variable.withString(key)],
      readsFrom: {bookSources},
    );

    final rows = await query.get();
    if (rows.isEmpty) return null;
    return _partFromRow(rows.first);
  }

  /// 按 URL 列表批量获取书源摘要（字段与 [getBookSourcePart] 一致）
  ///
  /// 开始校验前要判断「提交的源是否仍在库里」，逐个查是 2N 次往返
  ///（完整实体一次 + 摘要一次），批量化后各一次。
  Future<List<BookSourcePart>> getBookSourceParts(List<String> urls) async {
    if (urls.isEmpty) return [];
    final placeholders = List.filled(urls.length, '?').join(',');
    final query = customSelect(
      '$_partSelect WHERE b.book_source_url IN ($placeholders)',
      variables: urls.map(Variable.withString).toList(),
      readsFrom: {bookSources},
    );
    final rows = await query.get();
    return rows.map(_partFromRow).toList();
  }

  /// 检查书源是否存在（对应原项目 has）
  Future<bool> has(String key) async {
    // 对应原项目 BookSourceDao.kt Line 255-256
    // SELECT EXISTS(select 1 from book_sources where bookSourceUrl = :key)
    final result =
        await (selectOnly(bookSources)
              ..addColumns([const Constant(1)])
              ..where(bookSources.bookSourceUrl.equals(key)))
            .getSingleOrNull();
    return result != null;
  }

  /// 获取书源数量（对应原项目 allCount）
  Future<int> allCount() async {
    // 对应原项目 BookSourceDao.kt Line 252-253
    // select count(*) from book_sources
    final result = await (selectOnly(
      bookSources,
    )..addColumns([bookSources.bookSourceUrl.count()])).getSingleOrNull();
    return result?.read(bookSources.bookSourceUrl.count()) ?? 0;
  }

  /// 搜索书源（对应原项目 search）
  Future<List<bs.BookSource>> search(String searchKey) async {
    // 对应原项目 BookSourceDao.kt Line 37-45
    // select * from book_sources
    // where bookSourceName like '%' || :searchKey || '%'
    // or bookSourceGroup like '%' || :searchKey || '%'
    // or bookSourceUrl like '%' || :searchKey || '%'
    // or bookSourceComment like '%' || :searchKey || '%'
    // order by customOrder asc
    final rows =
        await (select(bookSources)
              ..where(
                (t) =>
                    t.bookSourceName.like('%$searchKey%') |
                    t.bookSourceGroup.like('%$searchKey%') |
                    t.bookSourceUrl.like('%$searchKey%') |
                    t.bookSourceComment.like('%$searchKey%'),
              )
              ..orderBy([(t) => OrderingTerm.asc(t.customOrder)]))
            .get();
    return rows.map((row) => _mapToBookSource(row)).toList();
  }

  /// 根据分组获取书源（对应原项目 getByGroup）
  Future<List<bs.BookSource>> getByGroup(String group) async {
    // 对应原项目 BookSourceDao.kt Line 148-151
    // select * from book_sources where bookSourceGroup like '%' || :group || '%' order by customOrder asc
    final rows =
        await (select(bookSources)
              ..where((t) => t.bookSourceGroup.like('%$group%'))
              ..orderBy([(t) => OrderingTerm.asc(t.customOrder)]))
            .get();
    return rows.map((row) => _mapToBookSource(row)).toList();
  }

  /// 根据分组获取启用的书源（对应原项目 getEnabledByGroup）
  Future<List<bs.BookSource>> getEnabledByGroup(String group) async {
    // 对应原项目 BookSourceDao.kt Line 153-162
    // select * from book_sources
    // where enabled = 1
    // and (bookSourceGroup = :group
    //     or bookSourceGroup like :group || ',%'
    //     or bookSourceGroup like  '%,' || :group
    //     or bookSourceGroup like  '%,' || :group || ',%')
    // order by customOrder asc
    final rows =
        await (select(bookSources)
              ..where(
                (t) =>
                    t.enabled.equals(1) &
                    (t.bookSourceGroup.equals(group) |
                        t.bookSourceGroup.like('$group,%') |
                        t.bookSourceGroup.like('%,$group') |
                        t.bookSourceGroup.like('%,$group,%')),
              )
              ..orderBy([(t) => OrderingTerm.asc(t.customOrder)]))
            .get();
    return rows.map((row) => _mapToBookSource(row)).toList();
  }

  /// 分组搜索（对应原项目 groupSearch）
  Future<List<bs.BookSource>> groupSearch(String searchKey) async {
    // 对应原项目 BookSourceDao.kt Line 69-77
    // select * from book_sources
    // where bookSourceGroup = :searchKey
    // or bookSourceGroup like :searchKey || ',%'
    // or bookSourceGroup like  '%,' || :searchKey
    // or bookSourceGroup like  '%,' || :searchKey || ',%'
    // order by customOrder asc
    final rows =
        await (select(bookSources)
              ..where(
                (t) =>
                    t.bookSourceGroup.equals(searchKey) |
                    t.bookSourceGroup.like('$searchKey,%') |
                    t.bookSourceGroup.like(',$searchKey') |
                    t.bookSourceGroup.like(',$searchKey,%'),
              )
              ..orderBy([(t) => OrderingTerm.asc(t.customOrder)]))
            .get();
    return rows.map((row) => _mapToBookSource(row)).toList();
  }

  // ==================== 插入/更新/删除方法 ====================

  /// 插入书源（对应原项目 insert）
  ///
  /// 支持单个插入和批量插入：
  /// - 单个插入：insertBookSource(bookSource: source1)
  /// - 批量插入：insertBookSource(bookSourcesList: [source1, source2])
  /// - 同时传入：insertBookSource(bookSource: s1, bookSourcesList: [s2, s3]) - 都执行
  Future<void> insertBookSource({
    bs.BookSource? bookSource,
    List<bs.BookSource>? bookSourcesList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Insert + vararg）
    await transaction(() async {
      final batchList = <BookSourcesCompanion>[];
      if (bookSource != null) {
        batchList.add(_bookSourceToCompanion(bookSource));
      }

      if (bookSourcesList != null && bookSourcesList.isNotEmpty) {
        batchList.addAll(
          bookSourcesList.map((source) => _bookSourceToCompanion(source)),
        );
      }

      if (batchList.isNotEmpty) {
        await batch((b) {
          b.insertAllOnConflictUpdate(bookSources, batchList);
        });
      }
    });
  }

  /// 更新书源（对应原项目 update）
  Future<int> updateBookSource(bs.BookSource bookSource) async {
    // 对应原项目 BookSourceDao.kt Line 261-262
    // @Update
    return await (update(bookSources)
          ..where((tbl) => tbl.bookSourceUrl.equals(bookSource.bookSourceUrl)))
        .write(_bookSourceToCompanion(bookSource));
  }

  /// 删除书源（对应原项目 delete）
  ///
  /// 在事务内级联删除搜索结果（对应原项目 Room ForeignKey CASCADE：
  /// SearchBook → BookSource，onDelete=CASCADE）
  Future<void> deleteBookSource(bs.BookSource bookSource) async {
    // 对应原项目 BookSourceDao.kt Line 264-265
    // @Delete
    await transaction(() async {
      // 级联删除搜索结果（drift 未定义外键约束，需手动级联）
      await SearchBookDao(attachedDatabase)
          .deleteByOrigin(bookSource.bookSourceUrl);
      // 级联清理校验状态：原项目靠 BookSourceCheckState 的外键 CASCADE，
      // legava 存在通用 cache 表里，必须按前缀手动删，否则重新导入
      // 同一个书源时仍会显示上一次的「校验失败」
      await CacheDao(attachedDatabase).deleteByKey(
        '${AppConst.checkStatusCachePrefix}${bookSource.bookSourceUrl}',
      );
      await (delete(
            bookSources,
          )..where((tbl) => tbl.bookSourceUrl.equals(bookSource.bookSourceUrl)))
          .go();
    });
  }

  /// 根据 URL 删除书源（对应原项目 delete(key)）
  ///
  /// 支持单个和批量删除：
  /// - 单个删除：deleteByUrl(key: url)
  /// - 批量删除：deleteByUrl(bookSourcesList: [s1, s2])
  ///
  /// 在事务内级联删除搜索结果（对应原项目 Room ForeignKey CASCADE：
  /// SearchBook → BookSource，onDelete=CASCADE）
  Future<void> deleteByUrl({
    String? key,
    List<bs.BookSource>? bookSourcesList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Transaction）
    await transaction(() async {
      // 单个删除
      if (key != null) {
        // 级联删除搜索结果（drift 未定义外键约束，需手动级联）
        await SearchBookDao(attachedDatabase).deleteByOrigin(key);
        // 级联清理校验状态（同 deleteBookSource 的说明）
        await CacheDao(attachedDatabase)
            .deleteByKey('${AppConst.checkStatusCachePrefix}$key');
        // 对应原项目 BookSourceDao.kt Line 267-268
        // delete from book_sources where bookSourceUrl = :key
        await (delete(
          bookSources,
        )..where((tbl) => tbl.bookSourceUrl.equals(key))).go();
      }

      // 批量删除
      if (bookSourcesList != null && bookSourcesList.isNotEmpty) {
        // 级联删除搜索结果（drift 未定义外键约束，需手动级联）
        // 一次性按 origin IN (...) 删除，避免在事务内产生 N 条 SQL
        await SearchBookDao(attachedDatabase).deleteByOrigins(
          bookSourcesList
              .map((item) => item.bookSourceUrl)
              .toList(growable: false),
        );
        // 级联清理校验状态（同 deleteBookSource 的说明）
        for (final item in bookSourcesList) {
          await CacheDao(attachedDatabase).deleteByKey(
            '${AppConst.checkStatusCachePrefix}${item.bookSourceUrl}',
          );
        }
        // 对应原项目 BookSourceDao.kt Line 270-275
        await batch((b) {
          for (final item in bookSourcesList) {
            b.delete(
              bookSources,
              BookSourcesCompanion(bookSourceUrl: Value(item.bookSourceUrl)),
            );
          }
        });
      }
    });
  }

  /// 批量删除书源（对应原项目 delete(bookSources: List< BookSourcePart >)）
  ///
  /// 对应原项目 BookSourceDao.kt Line 270-275:
  /// 在事务内级联删除搜索结果（对应原项目 Room ForeignKey CASCADE）
  Future<void> deleteBookSources(List<BookSourcePart> sources) async {
    // 使用 transaction 确保原子性（对应原项目 @Transaction）
    await transaction(() async {
      // 级联删除搜索结果（drift 未定义外键约束，需手动级联）
      await SearchBookDao(attachedDatabase).deleteByOrigins(
        sources.map((source) => source.bookSourceUrl).toList(growable: false),
      );
      // 级联清理校验状态（同 deleteBookSource 的说明）
      for (final source in sources) {
        await CacheDao(attachedDatabase).deleteByKey(
          '${AppConst.checkStatusCachePrefix}${source.bookSourceUrl}',
        );
      }
      await batch((b) {
        for (final source in sources) {
          // 对应原项目 Line 273: delete(bs.bookSourceUrl)
          b.delete(
            bookSources,
            BookSourcesCompanion(bookSourceUrl: Value(source.bookSourceUrl)),
          );
        }
      });
    });
  }

  // ==================== 更新方法 ====================

  /// 启用/禁用书源（对应原项目 enable）
  ///
  /// 支持单个和批量操作：
  /// - 单个启用：enable(bookSourceUrl: url, enable: true)
  /// - 批量启用：enable(enable: true, bookSourcesList: [s1, s2])
  Future<void> enable({
    String? bookSourceUrl,
    required bool enable,
    List<bs.BookSource>? bookSourcesList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Transaction）
    await transaction(() async {
      // 单个操作
      if (bookSourceUrl != null) {
        // 对应原项目 BookSourceDao.kt Line 289-290
        // update book_sources set enabled = :enable where bookSourceUrl = :bookSourceUrl
        await (update(bookSources)
              ..where((tbl) => tbl.bookSourceUrl.equals(bookSourceUrl)))
            .write(BookSourcesCompanion(enabled: Value(enable ? 1 : 0)));
      }

      // 批量操作
      if (bookSourcesList != null && bookSourcesList.isNotEmpty) {
        // 对应原项目 BookSourceDao.kt Line 292-297
        await batch((b) {
          for (final item in bookSourcesList) {
            b.update(
              bookSources,
              BookSourcesCompanion(enabled: Value(enable ? 1 : 0)),
              where: (tbl) => tbl.bookSourceUrl.equals(item.bookSourceUrl),
            );
          }
        });
      }
    });
  }

  /// 启用/禁用发现（对应原项目 enableExplore）
  ///
  /// 支持单个和批量操作：
  /// - 单个启用：enableExplore(bookSourceUrl: url, enable: true)
  /// - 批量启用：enableExplore(enable: true, bookSourcesList: [s1, s2])
  Future<void> enableExplore({
    String? bookSourceUrl,
    required bool enable,
    List<bs.BookSource>? bookSourcesList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Transaction）
    await transaction(() async {
      // 单个操作
      if (bookSourceUrl != null) {
        // 对应原项目 BookSourceDao.kt Line 299-300
        // update book_sources set enabledExplore = :enable where bookSourceUrl = :bookSourceUrl
        await (update(bookSources)
              ..where((tbl) => tbl.bookSourceUrl.equals(bookSourceUrl)))
            .write(BookSourcesCompanion(enabledExplore: Value(enable ? 1 : 0)));
      }

      // 批量操作
      if (bookSourcesList != null && bookSourcesList.isNotEmpty) {
        // 对应原项目 BookSourceDao.kt Line 302-307
        await batch((b) {
          for (final item in bookSourcesList) {
            b.update(
              bookSources,
              BookSourcesCompanion(enabledExplore: Value(enable ? 1 : 0)),
              where: (tbl) => tbl.bookSourceUrl.equals(item.bookSourceUrl),
            );
          }
        });
      }
    });
  }

  /// 更新排序（对应原项目 upOrder）
  ///
  /// 支持四种调用方式：
  /// - URL + order：upOrder(bookSourceUrl: url, customOrder: 1)
  /// - 单个对象：upOrder(bookSource: source)
  /// - 批量对象：upOrder(bookSourcesList: [s1, s2])
  /// - 批量部分对象：upOrder(bookSourcePartsList: [part1, part2])
  Future<void> upOrder({
    String? bookSourceUrl,
    int? customOrder,
    bs.BookSource? bookSource,
    List<bs.BookSource>? bookSourcesList,
    List<BookSourcePart>? bookSourcePartsList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Transaction）
    await transaction(() async {
      // 方式 1：URL + order
      if (bookSourceUrl != null && customOrder != null) {
        // 对应原项目 BookSourceDao.kt Line 309-313
        // update book_sources set customOrder = :customOrder where bookSourceUrl = :bookSourceUrl
        await (update(bookSources)
              ..where((tbl) => tbl.bookSourceUrl.equals(bookSourceUrl)))
            .write(BookSourcesCompanion(customOrder: Value(customOrder)));
      }

      // 方式 2：单个对象
      if (bookSource != null) {
        // 对应原项目 BookSourceDao.kt Line 322-324
        await (update(bookSources)..where(
              (tbl) => tbl.bookSourceUrl.equals(bookSource.bookSourceUrl),
            ))
            .write(
              BookSourcesCompanion(customOrder: Value(bookSource.customOrder)),
            );
      }

      // 方式 3：批量对象
      if (bookSourcesList != null && bookSourcesList.isNotEmpty) {
        // 对应原项目 BookSourceDao.kt Line 315-320
        await batch((b) {
          for (final item in bookSourcesList) {
            b.update(
              bookSources,
              BookSourcesCompanion(customOrder: Value(item.customOrder)),
              where: (tbl) => tbl.bookSourceUrl.equals(item.bookSourceUrl),
            );
          }
        });
      }

      // 方式 4：批量部分对象（对应原项目 upOrder(sources: List<BookSourcePart>)）
      if (bookSourcePartsList != null && bookSourcePartsList.isNotEmpty) {
        // 对应原项目 BookSourceDao.kt Line 315-320
        await batch((b) {
          for (final item in bookSourcePartsList) {
            b.update(
              bookSources,
              BookSourcesCompanion(customOrder: Value(item.customOrder)),
              where: (tbl) => tbl.bookSourceUrl.equals(item.bookSourceUrl),
            );
          }
        });
      }
    });
  }

  /// 更新分组（对应原项目 upGroup）
  ///
  /// 支持单个和批量操作：
  /// - URL + group：upGroup(bookSourceUrl: url, bookSourceGroup: "分组")
  /// - 批量对象：upGroup(bookSourcesList: [s1, s2])
  Future<void> upGroup({
    String? bookSourceUrl,
    String? bookSourceGroup,
    List<bs.BookSource>? bookSourcesList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Transaction）
    await transaction(() async {
      // 单个操作
      if (bookSourceUrl != null && bookSourceGroup != null) {
        // 对应原项目 BookSourceDao.kt Line 326-330
        // update book_sources set bookSourceGroup = :bookSourceGroup where bookSourceUrl = :bookSourceUrl
        await (update(
          bookSources,
        )..where((tbl) => tbl.bookSourceUrl.equals(bookSourceUrl))).write(
          BookSourcesCompanion(bookSourceGroup: Value(bookSourceGroup)),
        );
      }

      // 批量操作
      if (bookSourcesList != null && bookSourcesList.isNotEmpty) {
        // 对应原项目 BookSourceDao.kt Line 332-337
        await batch((b) {
          for (final item in bookSourcesList) {
            final group = item.bookSourceGroup;
            if (group != null && group.isNotEmpty) {
              b.update(
                bookSources,
                BookSourcesCompanion(bookSourceGroup: Value(group)),
                where: (tbl) => tbl.bookSourceUrl.equals(item.bookSourceUrl),
              );
            }
          }
        });
      }
    });
  }

  /// 轻量读取迁移所需的 URL + 分组。
  ///
  /// 不能走 `all`：那会读取并反序列化 mainJs/jsLib 等大字段，
  /// 书源多时首次进入书源管理页会卡顿 1-2 秒。
  Future<List<({String url, String group})>> getGroupMigrationRows() async {
    final rows = await customSelect(
      "SELECT book_source_url, book_source_group FROM book_sources "
      "WHERE book_source_group IS NOT NULL AND TRIM(book_source_group) <> ''",
      readsFrom: {bookSources},
    ).get();
    return rows
        .map(
          (row) => (
            url: row.read<String>('book_source_url'),
            group: row.read<String>('book_source_group'),
          ),
        )
        .toList(growable: false);
  }

  /// 批量更新分组字段，不读取完整书源实体。
  Future<void> upGroups(Map<String, String> groups) async {
    if (groups.isEmpty) return;
    await transaction(() async {
      await batch((b) {
        groups.forEach((url, group) {
          b.update(
            bookSources,
            BookSourcesCompanion(bookSourceGroup: Value(group)),
            where: (tbl) => tbl.bookSourceUrl.equals(url),
          );
        });
      });
    });
  }

  // ==================== 属性方法 ====================

  /// 获取最小排序值（对应原项目 minOrder）
  /// 获取最小排序值（对应原项目 minOrder）
  ///
  /// 对应原项目 BookSourceDao.kt Line 277-278:
  /// @get:Query("select min(customOrder) from book_sources")
  /// val minOrder: Int
  Future<int> get minOrder async {
    final result = await (selectOnly(
      bookSources,
    )..addColumns([bookSources.customOrder.min()])).getSingleOrNull();
    return result?.read(bookSources.customOrder.min()) ?? 0;
  }

  /// 获取最大排序值（对应原项目 maxOrder）
  ///
  /// 对应原项目 BookSourceDao.kt Line 280-281:
  /// @get:Query("select max(customOrder) from book_sources")
  /// val maxOrder: Int
  Future<int> get maxOrder async {
    final result = await (selectOnly(
      bookSources,
    )..addColumns([bookSources.customOrder.max()])).getSingleOrNull();
    return result?.read(bookSources.customOrder.max()) ?? 0;
  }

  /// 检查是否有重复排序（对应原项目 hasDuplicateOrder）
  Future<bool> hasDuplicateOrder() async {
    // 对应原项目 BookSourceDao.kt Line 283-287
    // select exists (select 1
    // from book_sources group by customOrder having count(customOrder) > 1)
    final query = customSelect(
      'SELECT EXISTS(SELECT 1 FROM book_sources GROUP BY custom_order HAVING COUNT(custom_order) > 1) AS has_dup',
      readsFrom: {bookSources},
    );

    final rows = await query.get();
    if (rows.isEmpty) return false;
    return rows.first.read<int>('has_dup') == 1;
  }

  /// 根据类型获取启用的书源（对应原项目 getEnabledByType）
  Future<List<bs.BookSource>> getEnabledByType(int type) async {
    // 对应原项目 BookSourceDao.kt Line 175-179
    // select * from book_sources
    // where bookUrlPattern != 'NONE' and bookSourceType = :type order by customOrder asc
    final rows =
        await (select(bookSources)
              ..where(
                (t) =>
                    t.bookUrlPattern.isNotNull() &
                    t.bookUrlPattern.isNotValue('NONE') &
                    t.bookSourceType.equals(type),
              )
              ..orderBy([(t) => OrderingTerm.asc(t.customOrder)]))
            .get();
    return rows.map((row) => _mapToBookSource(row)).toList();
  }

  /// 获取用于添加书籍的书源（对应原项目 getBookSourceAddBook）
  Future<bs.BookSource?> getBookSourceAddBook(String baseUrl) async {
    // 对应原项目 BookSourceDao.kt Line 181-182
    // select * from book_sources where enabled = 1 and bookSourceUrl = :baseUrl
    final row =
        await (select(bookSources)
              ..where(
                (t) => t.enabled.equals(1) & t.bookSourceUrl.equals(baseUrl),
              )
              ..limit(1))
            .getSingleOrNull();
    return row != null ? _mapToBookSource(row) : null;
  }

  /// 获取未分组的书源
  ///对应原项目 BookSourceDao.kt - val noGroup:List< BookSource >
  Future<List<bs.BookSource>> get noGroup async {
    final rows =
        await (select(bookSources)..where(
              (t) => t.bookSourceGroup.isNull() | t.bookSourceGroup.equals(''),
            ))
            .get();
    return rows.map((row) => _mapToBookSource(row)).toList();
  }

  /// 获取所有未分组书源
  ///对应原项目 BookSourceDao.kt - val allNoGroup:List< BookSource >
  Future<List<bs.BookSource>> get allNoGroup async {
    final rows =
        await (select(bookSources)..where(
              (t) =>
                  t.bookSourceGroup.isNull() |
                  t.bookSourceGroup.equals('') |
                  t.bookSourceGroup.like('%未分组%'),
            ))
            .get();
    return rows.map((row) => _mapToBookSource(row)).toList();
  }

  /// 获取所有启用发现的书源
  ///对应原项目 BookSourceDao.kt - val allEnabledExplore:List< BookSource >
  Future<List<bs.BookSource>> get allEnabledExplore async {
    final rows =
        await (select(bookSources)
              ..where((t) => t.enabledExplore.equals(1))
              ..orderBy([(t) => OrderingTerm.asc(t.customOrder)]))
            .get();
    return rows.map((row) => _mapToBookSource(row)).toList();
  }

  /// 获取所有禁用发现的书源
  ///对应原项目 BookSourceDao.kt - val allDisabledExplore:List< BookSource >
  Future<List<bs.BookSource>> get allDisabledExplore async {
    final rows =
        await (select(bookSources)
              ..where((t) => t.enabledExplore.equals(0))
              ..orderBy([(t) => OrderingTerm.asc(t.customOrder)]))
            .get();
    return rows.map((row) => _mapToBookSource(row)).toList();
  }

  /// 获取所有需要登录的书源
  ///对应原项目 BookSourceDao.kt - val allLogin:List< BookSource >
  Future<List<bs.BookSource>> get allLogin async {
    final rows = await (select(
      bookSources,
    )..where((t) => t.loginUrl.isNotNull() & t.loginUrl.isNotValue(''))).get();
    return rows.map((row) => _mapToBookSource(row)).toList();
  }

  // ==================== 分组处理方法 ====================

  /// 获取所有分组（对应原项目 allGroups）
  Future<List<String>> allGroups() async {
    // 对应原项目 BookSourceDao.kt Line 351
    // fun allGroups(): List<String> = dealGroups(allGroupsUnProcessed)
    final rawGroups = await _getAllGroupsUnProcessed();
    return _dealGroups(rawGroups);
  }

  /// 获取所有启用分组（对应原项目 allEnabledGroups）
  Future<List<String>> allEnabledGroups() async {
    // 对应原项目 BookSourceDao.kt Line 353
    // fun allEnabledGroups(): List<String> = dealGroups(allEnabledGroupsUnProcessed)
    final rawGroups = await _getEnabledGroupsUnProcessed();
    return _dealGroups(rawGroups);
  }

  /// 获取所有未处理的分组列表（内部方法）
  Future<List<String>> _getAllGroupsUnProcessed() async {
    // 对应原项目 BookSourceDao.kt Line 234-238
    // select distinct bookSourceGroup from book_sources where trim(bookSourceGroup) <> ''
    // 使用 customSelect 因为需要 trim() 函数
    // 注意：Drift 将驼峰命名转换为下划线命名
    final query = customSelect(
      'SELECT DISTINCT book_source_group FROM book_sources WHERE trim(book_source_group) <> \'\'',
      readsFrom: {bookSources},
    );

    final rows = await query.get();
    return rows
        .map((row) => row.read<String>('book_source_group'))
        .where((s) => s.isNotEmpty)
        .toList();
  }

  /// 获取所有启用的未处理分组列表（内部方法）
  Future<List<String>> _getEnabledGroupsUnProcessed() async {
    // 对应原项目 BookSourceDao.kt Line 240-244
    // select distinct bookSourceGroup from book_sources
    // where enabled = 1 and trim(bookSourceGroup) <> ''
    // 注意：Drift 将驼峰命名转换为下划线命名
    final query = customSelect(
      'SELECT DISTINCT book_source_group FROM book_sources WHERE enabled = 1 AND trim(book_source_group) <> \'\'',
      readsFrom: {bookSources},
    );

    final rows = await query.get();
    return rows
        .map((row) => row.read<String>('book_source_group'))
        .where((s) => s.isNotEmpty)
        .toList();
  }

  /// 处理分组列表（分割、去重、排序）（对应原项目 dealGroups）
  List<String> _dealGroups(List<String> list) {
    // 对应原项目 BookSourceDao.kt Line 339-349
    // private fun dealGroups(list: List<String>): List<String>
    final groups = <String>{};

    for (final item in list) {
      // 使用 AppPattern.splitGroupRegex 分割分组字符串
      final splitGroups = item.split(AppPattern.splitGroupRegex);
      for (final group in splitGroups) {
        final trimmed = group.trim();
        if (trimmed.isNotEmpty) {
          groups.add(trimmed);
        }
      }
    }

    // 按中文排序（对应原项目 BookSourceDao.kt Line 347: o1.cnCompare(o2)）
    return groups.toList()..sort((a, b) => a.cnCompare(b));
  }

  // ==================== 流式查询方法（使用 Drift watch()）====================

  /// 流式获取所有书源部分（对应原项目 flowAll）
  Stream<List<BookSourcePart>> flowAll() {
    // 对应原项目 BookSourceDao.kt Line 23-24
    // select * from book_sources_part order by customOrder asc
    // 注意：Drift 将驼峰命名转换为下划线命名
    final query = customSelect(
      'SELECT book_source_url, book_source_name, book_source_group, custom_order, enabled, enabled_explore, '
      'CASE WHEN login_url IS NOT NULL AND TRIM(login_url) <> \'\' THEN 1 ELSE 0 END AS hasLoginUrl, '
      'last_update_time, respond_time, weight, '
      'CASE WHEN explore_url IS NOT NULL AND TRIM(explore_url) <> \'\' THEN 1 ELSE 0 END AS hasExploreUrl, '
      'CASE WHEN main_js IS NOT NULL AND TRIM(main_js) <> \'\' THEN 1 ELSE 0 END AS hasJs '
      'FROM book_sources ORDER BY custom_order ASC',
      readsFrom: {bookSources},
    );

    return query.watch().map((rows) {
      return rows.map((row) => _mapToBookSourcePart(row)).toList();
    });
  }

  /// 流式搜索书源（对应原项目 flowSearch）
  Stream<List<BookSourcePart>> flowSearch(String searchKey) {
    // 对应原项目 BookSourceDao.kt Line 26-35
    // 注意：Drift 将驼峰命名转换为下划线命名
    //
    // ⚠️ 不要 join `book_sources_part`：原项目里那是 `@DatabaseView`，
    // legava 没有创建它，join 会直接抛
    // `SqliteException: no such table: book_sources_part`，
    // 导致搜索输一个字书源列表就整片失败。
    // 这些字段本来就在 book_sources 里，单表查询即可。
    final query = customSelect(
      'SELECT book_source_url, book_source_name, book_source_group, custom_order, '
      'enabled, enabled_explore, '
      'CASE WHEN login_url IS NOT NULL AND TRIM(login_url) <> \'\' THEN 1 ELSE 0 END AS hasLoginUrl, '
      'last_update_time, respond_time, weight, '
      'CASE WHEN explore_url IS NOT NULL AND TRIM(explore_url) <> \'\' THEN 1 ELSE 0 END AS hasExploreUrl, '
      'CASE WHEN main_js IS NOT NULL AND TRIM(main_js) <> \'\' THEN 1 ELSE 0 END AS hasJs '
      'FROM book_sources '
      'WHERE book_source_name LIKE ? OR book_source_group LIKE ? OR book_source_url LIKE ? OR book_source_comment LIKE ? '
      'ORDER BY custom_order ASC',
      variables: [
        Variable.withString('%$searchKey%'),
        Variable.withString('%$searchKey%'),
        Variable.withString('%$searchKey%'),
        Variable.withString('%$searchKey%'),
      ],
      readsFrom: {bookSources},
    );

    return query.watch().map((rows) {
      return rows.map((row) => _mapToBookSourcePart(row)).toList();
    });
  }

  /// 流式搜索书源，并匹配检验详情（对应上游 flowSearchWithCheckDetail）。
  Stream<List<BookSourcePart>> flowSearchWithCheckDetail(String searchKey) {
    final pattern = '%$searchKey%';
    final query = customSelect(
      '${_partSelect}WHERE b.book_source_name LIKE ? '
      'OR b.book_source_group LIKE ? OR b.book_source_url LIKE ? '
      'OR b.book_source_comment LIKE ? OR COALESCE(c.detail, '
      ') LIKE ? '
      'ORDER BY b.custom_order ASC',
      variables: [
        Variable.withString(pattern),
        Variable.withString(pattern),
        Variable.withString(pattern),
        Variable.withString(pattern),
        Variable.withString(pattern),
      ],
      readsFrom: {bookSources},
    );
    return query.watch().map((rows) {
      return rows.map(_partFromRow).toList();
    });
  }

  /// 流式获取启用的书源（对应原项目 flowEnabled）
  Stream<List<BookSourcePart>> flowEnabled() {
    // 对应原项目 BookSourceDao.kt Line 79-80
    // 注意：Drift 将驼峰命名转换为下划线命名
    final query = customSelect(
      'SELECT book_source_url, book_source_name, book_source_group, custom_order, enabled, enabled_explore, '
      'CASE WHEN login_url IS NOT NULL AND TRIM(login_url) <> \'\' THEN 1 ELSE 0 END AS hasLoginUrl, '
      'last_update_time, respond_time, weight, '
      'CASE WHEN explore_url IS NOT NULL AND TRIM(explore_url) <> \'\' THEN 1 ELSE 0 END AS hasExploreUrl, '
      'CASE WHEN main_js IS NOT NULL AND TRIM(main_js) <> \'\' THEN 1 ELSE 0 END AS hasJs '
      'FROM book_sources WHERE enabled = 1 ORDER BY custom_order ASC',
      readsFrom: {bookSources},
    );

    return query.watch().map((rows) {
      return rows.map((row) => _mapToBookSourcePart(row)).toList();
    });
  }

  /// 流式获取禁用的书源（对应原项目 flowDisabled）
  Stream<List<BookSourcePart>> flowDisabled() {
    // 对应原项目 BookSourceDao.kt Line 82-83
    // 注意：Drift 将驼峰命名转换为下划线命名
    final query = customSelect(
      'SELECT book_source_url, book_source_name, book_source_group, custom_order, enabled, enabled_explore, '
      'CASE WHEN login_url IS NOT NULL AND TRIM(login_url) <> \'\' THEN 1 ELSE 0 END AS hasLoginUrl, '
      'last_update_time, respond_time, weight, '
      'CASE WHEN explore_url IS NOT NULL AND TRIM(explore_url) <> \'\' THEN 1 ELSE 0 END AS hasExploreUrl '
      'FROM book_sources WHERE enabled = 0 ORDER BY custom_order ASC',
      readsFrom: {bookSources},
    );

    return query.watch().map((rows) {
      return rows.map((row) => _mapToBookSourcePart(row)).toList();
    });
  }

  /// 流式获取发现书源（对应原项目 flowExplore）
  Stream<List<BookSourcePart>> flowExplore() {
    // 对应原项目 BookSourceDao.kt Line 85-89
    // 注意：Drift 将驼峰命名转换为下划线命名
    final query = customSelect(
      'SELECT book_source_url, book_source_name, book_source_group, custom_order, enabled, enabled_explore, '
      'CASE WHEN login_url IS NOT NULL AND TRIM(login_url) <> \'\' THEN 1 ELSE 0 END AS hasLoginUrl, '
      'last_update_time, respond_time, weight, '
      'CASE WHEN explore_url IS NOT NULL AND TRIM(explore_url) <> \'\' THEN 1 ELSE 0 END AS hasExploreUrl '
      'FROM book_sources WHERE enabled_explore = 1 AND (explore_url IS NOT NULL AND TRIM(explore_url) <> \'\') ORDER BY custom_order ASC',
      readsFrom: {bookSources},
    );

    return query.watch().map((rows) {
      return rows.map((row) => _mapToBookSourcePart(row)).toList();
    });
  }

  /// 流式获取登录书源（对应原项目 flowLogin）
  Stream<List<BookSourcePart>> flowLogin() {
    // 对应原项目 BookSourceDao.kt Line 91-92
    // 注意：Drift 将驼峰命名转换为下划线命名
    final query = customSelect(
      'SELECT book_source_url, book_source_name, book_source_group, custom_order, enabled, enabled_explore, '
      'CASE WHEN login_url IS NOT NULL AND TRIM(login_url) <> \'\' THEN 1 ELSE 0 END AS hasLoginUrl, '
      'last_update_time, respond_time, weight, '
      'CASE WHEN explore_url IS NOT NULL AND TRIM(explore_url) <> \'\' THEN 1 ELSE 0 END AS hasExploreUrl '
      'FROM book_sources WHERE login_url IS NOT NULL AND TRIM(login_url) <> \'\' ORDER BY custom_order ASC',
      readsFrom: {bookSources},
    );

    return query.watch().map((rows) {
      return rows.map((row) => _mapToBookSourcePart(row)).toList();
    });
  }

  /// 流式获取未分组书源（对应原项目 flowNoGroup）
  Stream<List<BookSourcePart>> flowNoGroup() {
    // 对应原项目 BookSourceDao.kt Line 94-99
    // 注意：Drift 将驼峰命名转换为下划线命名
    final query = customSelect(
      'SELECT book_source_url, book_source_name, book_source_group, custom_order, enabled, enabled_explore, '
      'CASE WHEN login_url IS NOT NULL AND TRIM(login_url) <> \'\' THEN 1 ELSE 0 END AS hasLoginUrl, '
      'last_update_time, respond_time, weight, '
      'CASE WHEN explore_url IS NOT NULL AND TRIM(explore_url) <> \'\' THEN 1 ELSE 0 END AS hasExploreUrl '
      'FROM book_sources WHERE book_source_group IS NULL OR book_source_group = \'\' OR book_source_group LIKE \'%未分组%\' ORDER BY custom_order ASC',
      readsFrom: {bookSources},
    );

    return query.watch().map((rows) {
      return rows.map((row) => _mapToBookSourcePart(row)).toList();
    });
  }

  /// 流式获取所有分组列表（对应原项目 flowGroupsUnProcessed）
  Stream<List<String>> flowGroupsUnProcessed() {
    // 对应原项目 BookSourceDao.kt Line 143
    // 注意：原项目返回 Flow<List<String>>，这里使用 watch()
    // 注意：Drift 将驼峰命名转换为下划线命名
    final query = customSelect(
      'SELECT DISTINCT book_source_group FROM book_sources WHERE book_source_group IS NOT NULL AND TRIM(book_source_group) <> \'\'',
      readsFrom: {bookSources},
    );

    return query.watch().map((rows) {
      final groups = <String>{};
      for (final row in rows) {
        final groupStr = row.read<String?>('book_source_group');
        if (groupStr != null && groupStr.isNotEmpty) {
          final splitGroups = groupStr.split(AppPattern.splitGroupRegex);
          for (final group in splitGroups) {
            final trimmed = group.trim();
            if (trimmed.isNotEmpty) {
              groups.add(trimmed);
            }
          }
        }
      }
      return groups.toList()..sort((a, b) => a.cnCompare(b));
    });
  }

  /// 流式获取启用书源的分组列表（对应原项目 flowEnabledGroupsUnProcessed）
  Stream<List<String>> flowEnabledGroupsUnProcessed() {
    // 对应原项目 BookSourceDao.kt Line 146-149
    // 注意：Drift 将驼峰命名转换为下划线命名
    final query = customSelect(
      'SELECT DISTINCT book_source_group FROM book_sources WHERE enabled = 1 AND book_source_group IS NOT NULL AND TRIM(book_source_group) <> \'\'',
      readsFrom: {bookSources},
    );

    return query.watch().map((rows) {
      final groups = <String>{};
      for (final row in rows) {
        final groupStr = row.read<String?>('book_source_group');
        if (groupStr != null && groupStr.isNotEmpty) {
          final splitGroups = groupStr.split(AppPattern.splitGroupRegex);
          for (final group in splitGroups) {
            final trimmed = group.trim();
            if (trimmed.isNotEmpty) {
              groups.add(trimmed);
            }
          }
        }
      }
      return groups.toList()..sort((a, b) => a.cnCompare(b));
    });
  }

  /// 流式获取发现书源的分组列表（对应原项目 flowExploreGroupsUnProcessed）
  Stream<List<String>> flowExploreGroupsUnProcessed() {
    // 对应原项目 BookSourceDao.kt L138-145:
    //   select distinct bookSourceGroup from book_sources
    //   where enabledExplore = 1
    //   and trim(exploreUrl) <> ''
    //   and trim(bookSourceGroup) <> ''
    //   order by customOrder
    // 注意：Drift 将驼峰命名转换为下划线命名
    final query = customSelect(
      'SELECT DISTINCT book_source_group FROM book_sources '
      'WHERE enabled_explore = 1 '
      'AND TRIM(explore_url) <> \'\' '
      'AND book_source_group IS NOT NULL '
      'AND TRIM(book_source_group) <> \'\' '
      'ORDER BY custom_order',
      readsFrom: {bookSources},
    );

    return query.watch().map((rows) {
      final groups = <String>{};
      for (final row in rows) {
        final groupStr = row.read<String?>('book_source_group');
        if (groupStr != null && groupStr.isNotEmpty) {
          final splitGroups = groupStr.split(AppPattern.splitGroupRegex);
          for (final group in splitGroups) {
            final trimmed = group.trim();
            if (trimmed.isNotEmpty) {
              groups.add(trimmed);
            }
          }
        }
      }
      return groups.toList()..sort((a, b) => a.cnCompare(b));
    });
  }

  /// 流式搜索启用的书源（对应原项目 flowSearchEnabled）
  Stream<List<BookSourcePart>> flowSearchEnabled(String searchKey) {
    // 对应原项目 BookSourceDao.kt Line 47-57
    final query = customSelect(
      'SELECT b.book_source_url, b.book_source_name, b.book_source_group, b.custom_order, b.enabled, b.enabled_explore, '
      'CASE WHEN b.login_url IS NOT NULL AND TRIM(b.login_url) <> \'\' THEN 1 ELSE 0 END AS hasLoginUrl, '
      'b.last_update_time, b.respond_time, b.weight, '
      'CASE WHEN b.explore_url IS NOT NULL AND TRIM(b.explore_url) <> \'\' THEN 1 ELSE 0 END AS hasExploreUrl '
      'FROM book_sources b '
      'WHERE b.enabled = 1 AND (b.book_source_name LIKE ? OR b.book_source_group LIKE ? OR b.book_source_url LIKE ? OR b.book_source_comment LIKE ?) '
      'ORDER BY b.custom_order ASC',
      variables: [
        Variable.withString('%$searchKey%'),
        Variable.withString('%$searchKey%'),
        Variable.withString('%$searchKey%'),
        Variable.withString('%$searchKey%'),
      ],
      readsFrom: {bookSources},
    );

    return query.watch().map((rows) {
      return rows.map((row) => _mapToBookSourcePart(row)).toList();
    });
  }

  /// 流式分组搜索（对应原项目 flowGroupSearch）
  Stream<List<BookSourcePart>> flowGroupSearch(String searchKey) {
    // 对应原项目 BookSourceDao.kt Line 59-67
    final query = customSelect(
      'SELECT book_source_url, book_source_name, book_source_group, custom_order, enabled, enabled_explore, '
      'CASE WHEN login_url IS NOT NULL AND TRIM(login_url) <> \'\' THEN 1 ELSE 0 END AS hasLoginUrl, '
      'last_update_time, respond_time, weight, '
      'CASE WHEN explore_url IS NOT NULL AND TRIM(explore_url) <> \'\' THEN 1 ELSE 0 END AS hasExploreUrl '
      'FROM book_sources '
      'WHERE book_source_group = ? OR book_source_group LIKE ? OR book_source_group LIKE ? OR book_source_group LIKE ? '
      'ORDER BY custom_order ASC',
      variables: [
        Variable.withString(searchKey),
        Variable.withString('$searchKey,%'),
        Variable.withString(',$searchKey'),
        Variable.withString(',$searchKey,%'),
      ],
      readsFrom: {bookSources},
    );

    return query.watch().map((rows) {
      return rows.map((row) => _mapToBookSourcePart(row)).toList();
    });
  }

  /// 流式获取启用发现的书源（对应原项目 flowEnabledExplore）
  Stream<List<BookSourcePart>> flowEnabledExplore() {
    // 对应原项目 BookSourceDao.kt Line 101-102
    final query = customSelect(
      'SELECT book_source_url, book_source_name, book_source_group, custom_order, enabled, enabled_explore, '
      'CASE WHEN login_url IS NOT NULL AND TRIM(login_url) <> \'\' THEN 1 ELSE 0 END AS hasLoginUrl, '
      'last_update_time, respond_time, weight, '
      'CASE WHEN explore_url IS NOT NULL AND TRIM(explore_url) <> \'\' THEN 1 ELSE 0 END AS hasExploreUrl '
      'FROM book_sources WHERE enabled_explore = 1 ORDER BY custom_order ASC',
      readsFrom: {bookSources},
    );

    return query.watch().map((rows) {
      return rows.map((row) => _mapToBookSourcePart(row)).toList();
    });
  }

  /// 流式获取禁用发现的书源（对应原项目 flowDisabledExplore）
  Stream<List<BookSourcePart>> flowDisabledExplore() {
    // 对应原项目 BookSourceDao.kt Line 104-105
    final query = customSelect(
      'SELECT book_source_url, book_source_name, book_source_group, custom_order, enabled, enabled_explore, '
      'CASE WHEN login_url IS NOT NULL AND TRIM(login_url) <> \'\' THEN 1 ELSE 0 END AS hasLoginUrl, '
      'last_update_time, respond_time, weight, '
      'CASE WHEN explore_url IS NOT NULL AND TRIM(explore_url) <> \'\' THEN 1 ELSE 0 END AS hasExploreUrl '
      'FROM book_sources WHERE enabled_explore = 0 ORDER BY custom_order ASC',
      readsFrom: {bookSources},
    );

    return query.watch().map((rows) {
      return rows.map((row) => _mapToBookSourcePart(row)).toList();
    });
  }

  /// 流式获取指定关键词的发现书源（对应原项目 flowExplore）
  Stream<List<BookSourcePart>> flowExploreByKey(String key) {
    // 对应原项目 BookSourceDao.kt Line 107-115
    final query = customSelect(
      'SELECT book_source_url, book_source_name, book_source_group, custom_order, enabled, enabled_explore, '
      'CASE WHEN login_url IS NOT NULL AND TRIM(login_url) <> \'\' THEN 1 ELSE 0 END AS hasLoginUrl, '
      'last_update_time, respond_time, weight, '
      'CASE WHEN explore_url IS NOT NULL AND TRIM(explore_url) <> \'\' THEN 1 ELSE 0 END AS hasExploreUrl '
      'FROM book_sources '
      'WHERE enabled_explore = 1 AND (explore_url IS NOT NULL AND TRIM(explore_url) <> \'\') '
      'AND (book_source_group LIKE ? OR book_source_name LIKE ?) '
      'ORDER BY custom_order ASC',
      variables: [Variable.withString('%$key%'), Variable.withString('%$key%')],
      readsFrom: {bookSources},
    );

    return query.watch().map((rows) {
      return rows.map((row) => _mapToBookSourcePart(row)).toList();
    });
  }

  /// 流式获取指定分组的发现书源（对应原项目 flowGroupExplore）
  Stream<List<BookSourcePart>> flowGroupExplore(String key) {
    // 对应原项目 BookSourceDao.kt Line 117-127
    final query = customSelect(
      'SELECT book_source_url, book_source_name, book_source_group, custom_order, enabled, enabled_explore, '
      'CASE WHEN login_url IS NOT NULL AND TRIM(login_url) <> \'\' THEN 1 ELSE 0 END AS hasLoginUrl, '
      'last_update_time, respond_time, weight, '
      'CASE WHEN explore_url IS NOT NULL AND TRIM(explore_url) <> \'\' THEN 1 ELSE 0 END AS hasExploreUrl '
      'FROM book_sources '
      'WHERE enabled_explore = 1 AND (explore_url IS NOT NULL AND TRIM(explore_url) <> \'\') '
      'AND (book_source_group = ? OR book_source_group LIKE ? OR book_source_group LIKE ? OR book_source_group LIKE ?) '
      'ORDER BY custom_order ASC',
      variables: [
        Variable.withString(key),
        Variable.withString('$key,%'),
        Variable.withString(',$key'),
        Variable.withString(',$key,%'),
      ],
      readsFrom: {bookSources},
    );

    return query.watch().map((rows) {
      return rows.map((row) => _mapToBookSourcePart(row)).toList();
    });
  }

  /// 根据分组获取启用的书源部分信息（对应原项目 getEnabledPartByGroup）
  Future<List<BookSourcePart>> getEnabledPartByGroup(String group) async {
    // 对应原项目 BookSourceDao.kt Line 164-173
    final query = customSelect(
      'SELECT book_source_url, book_source_name, book_source_group, custom_order, enabled, enabled_explore, '
      'CASE WHEN login_url IS NOT NULL AND TRIM(login_url) <> \'\' THEN 1 ELSE 0 END AS hasLoginUrl, '
      'last_update_time, respond_time, weight, '
      'CASE WHEN explore_url IS NOT NULL AND TRIM(explore_url) <> \'\' THEN 1 ELSE 0 END AS hasExploreUrl '
      'FROM book_sources '
      'WHERE enabled = 1 AND (book_source_group = ? OR book_source_group LIKE ? OR book_source_group LIKE ? OR book_source_group LIKE ?) '
      'ORDER BY custom_order ASC',
      variables: [
        Variable.withString(group),
        Variable.withString('$group,%'),
        Variable.withString(',$group'),
        Variable.withString(',$group,%'),
      ],
      readsFrom: {bookSources},
    );

    final rows = await query.get();
    return rows.map((row) => _mapToBookSourcePart(row)).toList();
  }

  /// 获取所有书源部分信息
  ///对应原项目 BookSourceDao.kt - val allPart:List< BookSourcePart >
  Future<List<BookSourcePart>> get allPart async {
    final query = customSelect(
      'SELECT book_source_url, book_source_name, book_source_group, custom_order, enabled, enabled_explore, '
      'CASE WHEN login_url IS NOT NULL AND TRIM(login_url) <> \'\' THEN 1 ELSE 0 END AS hasLoginUrl, '
      'last_update_time, respond_time, weight, '
      'CASE WHEN explore_url IS NOT NULL AND TRIM(explore_url) <> \'\' THEN 1 ELSE 0 END AS hasExploreUrl '
      'FROM book_sources ORDER BY custom_order ASC',
      readsFrom: {bookSources},
    );

    final rows = await query.get();
    return rows.map((row) => _mapToBookSourcePart(row)).toList();
  }

  /// 获取所有启用书源的部分信息（对应原项目 allEnabledPart）
  ///
  /// 对应原项目 BookSourceDao.kt Line 206-207:
  /// @Query("SELECT ... FROM book_sources WHERE enabled = 1 ORDER BY customOrder ASC")
  /// val allEnabledPart: List< BookSourcePart >
  Future<List<BookSourcePart>> get allEnabledPart async {
    final query = customSelect(
      'SELECT book_source_url, book_source_name, book_source_group, custom_order, enabled, enabled_explore, '
      'CASE WHEN login_url IS NOT NULL AND TRIM(login_url) <> \'\' THEN 1 ELSE 0 END AS hasLoginUrl, '
      'last_update_time, respond_time, weight, '
      'CASE WHEN explore_url IS NOT NULL AND TRIM(explore_url) <> \'\' THEN 1 ELSE 0 END AS hasExploreUrl '
      'FROM book_sources WHERE enabled = 1 ORDER BY custom_order ASC',
      readsFrom: {bookSources},
    );

    final rows = await query.get();
    return rows.map((row) => _mapToBookSourcePart(row)).toList();
  }

  /// 获取有书籍 URL 模式的书源部分信息（对应原项目 hasBookUrlPattern）
  ///
  /// 对应原项目 BookSourceDao.kt Line 184-192:
  /// @get:Query("select bp.* from book_sources b join book_sources_part bp ...")
  /// val hasBookUrlPattern: List< BookSourcePart >
  Future<List<BookSourcePart>> get hasBookUrlPattern async {
    final query = customSelect(
      'SELECT b.book_source_url, b.book_source_name, b.book_source_group, b.custom_order, b.enabled, b.enabled_explore, '
      'CASE WHEN b.login_url IS NOT NULL AND TRIM(b.login_url) <> \'\' THEN 1 ELSE 0 END AS hasLoginUrl, '
      'b.last_update_time, b.respond_time, b.weight, '
      'CASE WHEN b.explore_url IS NOT NULL AND TRIM(b.explore_url) <> \'\' THEN 1 ELSE 0 END AS hasExploreUrl '
      'FROM book_sources b '
      'WHERE b.enabled = 1 AND TRIM(b.book_url_pattern) <> \'\' AND TRIM(b.book_url_pattern) <> \'NONE\' '
      'ORDER BY b.custom_order',
      readsFrom: {bookSources},
    );

    final rows = await query.get();
    return rows.map((row) => _mapToBookSourcePart(row)).toList();
  }

  /// 获取「已启用且配置了书籍 URL 匹配模式」的书源精简信息
  ///
  /// 与 [hasBookUrlPattern] 的区别：本方法额外返回 `bookUrlPattern` 本身，
  /// 只取 3 个窄列，不读取 rule* / jsLib 等大字段。
  ///
  /// 用于「通过 URL 添加书籍」场景：原先入口只拿到不含 pattern 的
  /// [BookSourcePart]，为了匹配 pattern 只能对每个候选书源再查一次整行
  /// （URL 数 × 书源数 次全行查询）。改为一次查询把这些列全部取回后，
  /// 匹配过程不再产生任何数据库访问。
  Future<List<BookSourceUrlPattern>> get bookUrlPatternSources async {
    final query = customSelect(
      'SELECT book_source_url, book_source_name, book_url_pattern '
      'FROM book_sources '
      "WHERE enabled = 1 AND TRIM(COALESCE(book_url_pattern, '')) <> '' "
      "  AND TRIM(book_url_pattern) <> 'NONE' "
      'ORDER BY custom_order',
      readsFrom: {bookSources},
    );

    final rows = await query.get();
    return rows
        .map(
          (row) => BookSourceUrlPattern(
            bookSourceUrl: row.read<String>('book_source_url'),
            bookSourceName: row.read<String>('book_source_name'),
            bookUrlPattern: row.readNullable<String>('book_url_pattern'),
          ),
        )
        .toList(growable: false);
  }

  /// 获取所有文本类型启用书源的部分信息
  ///对应原项目 BookSourceDao.kt - val allTextEnabledPart:List< BookSourcePart >
  Future<List<BookSourcePart>> get allTextEnabledPart async {
    final query = customSelect(
      'SELECT b.book_source_url, b.book_source_name, b.book_source_group, b.custom_order, b.enabled, b.enabled_explore, '
      'CASE WHEN b.login_url IS NOT NULL AND TRIM(b.login_url) <> \'\' THEN 1 ELSE 0 END AS hasLoginUrl, '
      'b.last_update_time, b.respond_time, b.weight, '
      'CASE WHEN b.explore_url IS NOT NULL AND TRIM(b.explore_url) <> \'\' THEN 1 ELSE 0 END AS hasExploreUrl '
      'FROM book_sources b '
      'WHERE b.enabled = 1 AND b.book_source_type = 0 '
      'ORDER BY b.custom_order',
      readsFrom: {bookSources},
    );

    final rows = await query.get();
    return rows.map((row) => _mapToBookSourcePart(row)).toList();
  }

  /// 获取所有未处理的分组列表
  ///对应原项目 BookSourceDao.kt - val allGroupsUnProcessed:List< String >
  Future<List<String>> get allGroupsUnProcessed async {
    return await _getAllGroupsUnProcessed();
  }

  /// 获取所有启用未处理的分组列表
  ///对应原项目 BookSourceDao.kt - val allEnabledGroupsUnProcessed:List< String >
  Future<List<String>> get allEnabledGroupsUnProcessed async {
    return await _getEnabledGroupsUnProcessed();
  }

  /// 流式获取所有分组（对应原项目 flowGroups）
  Stream<List<String>> flowGroups() {
    // 对应原项目 BookSourceDao.kt Line 355-359
    return flowGroupsUnProcessed().map((list) => _dealGroups(list));
  }

  /// 流式获取启用分组（对应原项目 flowEnabledGroups）
  Stream<List<String>> flowEnabledGroups() {
    // 对应原项目 BookSourceDao.kt Line 367-371
    return flowEnabledGroupsUnProcessed().map((list) => _dealGroups(list));
  }

  /// 流式获取发现分组（对应原项目 flowExploreGroups）
  Stream<List<String>> flowExploreGroups() {
    // 对应原项目 BookSourceDao.kt Line 361-365
    return flowExploreGroupsUnProcessed().map((list) => _dealGroups(list));
  }

  // ==================== 私有方法 ====================

  /// 将 customSelect 查询结果映射到 BookSourcePart 实体
  BookSourcePart _mapToBookSourcePart(dynamic row) {
    // hasJs 是后加的派生列，老查询（分组/搜索等十几个 SQL）没查它。
    // 用 row.data 容错读取，缺列时回退 false，避免把这些 SQL 逐个改一遍。
    final hasJs = (row.data['hasJs'] as int? ?? 0) == 1;
    return BookSourcePart(
      bookSourceUrl: row.read<String>('book_source_url'),
      bookSourceName: row.read<String>('book_source_name'),
      bookSourceGroup: row.read<String?>('book_source_group'),
      customOrder: row.read<int>('custom_order'),
      enabled: row.read<int>('enabled') == 1,
      enabledExplore: row.read<int>('enabled_explore') == 1,
      hasLoginUrl: row.read<int>('hasLoginUrl') == 1,
      lastUpdateTime: row.read<int>('last_update_time'),
      respondTime: row.read<int>('respond_time'),
      weight: row.read<int>('weight'),
      hasExploreUrl: row.read<int>('hasExploreUrl') == 1,
      hasJs: hasJs,
    );
  }

  /// 从 JSON 字符串解析 ExploreRule
  dynamic _parseExploreRule(String? jsonStr) {
    if (jsonStr == null || jsonStr.isEmpty) return null;
    try {
      final json = jsonDecode(jsonStr) as Map<String, dynamic>;
      return ExploreRule.fromJson(json);
    } catch (e) {
      // 解析失败，返回 null
      return null;
    }
  }

  /// 从 JSON 字符串解析 SearchRule
  dynamic _parseSearchRule(String? jsonStr) {
    if (jsonStr == null || jsonStr.isEmpty) return null;
    try {
      final json = jsonDecode(jsonStr) as Map<String, dynamic>;
      return SearchRule.fromJson(json);
    } catch (e) {
      return null;
    }
  }

  /// 从 JSON 字符串解析 BookInfoRule
  dynamic _parseBookInfoRule(String? jsonStr) {
    if (jsonStr == null || jsonStr.isEmpty) return null;
    try {
      final json = jsonDecode(jsonStr) as Map<String, dynamic>;
      return BookInfoRule.fromJson(json);
    } catch (e) {
      return null;
    }
  }

  /// 从 JSON 字符串解析 TocRule
  dynamic _parseTocRule(String? jsonStr) {
    if (jsonStr == null || jsonStr.isEmpty) return null;
    try {
      final json = jsonDecode(jsonStr) as Map<String, dynamic>;
      return TocRule.fromJson(json);
    } catch (e) {
      return null;
    }
  }

  /// 从 JSON 字符串解析 ContentRule
  dynamic _parseContentRule(String? jsonStr) {
    if (jsonStr == null || jsonStr.isEmpty) return null;
    try {
      final json = jsonDecode(jsonStr) as Map<String, dynamic>;
      return ContentRule.fromJson(json);
    } catch (e) {
      return null;
    }
  }

  /// 从 JSON 字符串解析 ReviewRule
  dynamic _parseReviewRule(String? jsonStr) {
    if (jsonStr == null || jsonStr.isEmpty) return null;
    try {
      final json = jsonDecode(jsonStr) as Map<String, dynamic>;
      return ReviewRule.fromJson(json);
    } catch (e) {
      return null;
    }
  }

  /// 将规则对象序列化为 JSON 字符串（失败需记录，不能静默丢弃规则）
  String? _encodeRuleJson(Map<String, dynamic> json) {
    try {
      return jsonEncode(json);
    } catch (e) {
      Debug.log(msg: '序列化书源规则失败: $e');
      return null;
    }
  }

  /// 将 ExploreRule 序列化为 JSON 字符串
  String? _serializeExploreRule(ExploreRule? rule) =>
      rule == null ? null : _encodeRuleJson(rule.toJson());

  /// 将 SearchRule 序列化为 JSON 字符串
  String? _serializeSearchRule(SearchRule? rule) =>
      rule == null ? null : _encodeRuleJson(rule.toJson());

  /// 将 BookInfoRule 序列化为 JSON 字符串
  String? _serializeBookInfoRule(BookInfoRule? rule) =>
      rule == null ? null : _encodeRuleJson(rule.toJson());

  /// 将 TocRule 序列化为 JSON 字符串
  String? _serializeTocRule(TocRule? rule) =>
      rule == null ? null : _encodeRuleJson(rule.toJson());

  /// 将 ContentRule 序列化为 JSON 字符串
  String? _serializeContentRule(ContentRule? rule) =>
      rule == null ? null : _encodeRuleJson(rule.toJson());

  /// 将 ReviewRule 序列化为 JSON 字符串
  String? _serializeReviewRule(ReviewRule? rule) =>
      rule == null ? null : _encodeRuleJson(rule.toJson());

  /// 将 Drift 行数据映射到 BookSource 实体
  bs.BookSource _mapToBookSource(dynamic row) {
    return bs.BookSource(
      bookSourceUrl: row.bookSourceUrl as String,
      bookSourceName: row.bookSourceName as String,
      bookSourceGroup: row.bookSourceGroup as String?,
      bookSourceType: row.bookSourceType as int,
      bookUrlPattern: row.bookUrlPattern as String?,
      customOrder: row.customOrder as int,
      enabled: (row.enabled as int) == 1,
      enabledExplore: (row.enabledExplore as int) == 1,
      jsLib: row.jsLib as String?,
      enabledCookieJar: (row.enabledCookieJar as int?) == 1, // int? -> bool
      concurrentRate: row.concurrentRate as String?,
      header: row.header as String?,
      loginUrl: row.loginUrl as String?,
      loginUi: row.loginUi as String?,
      loginCheckJs: row.loginCheckJs as String?,
      coverDecodeJs: row.coverDecodeJs as String?,
      bookSourceComment: row.bookSourceComment as String?,
      variableComment: row.variableComment as String?,
      lastUpdateTime: row.lastUpdateTime as int,
      respondTime: row.respondTime as int,
      weight: row.weight as int,
      exploreUrl: row.exploreUrl as String?,
      exploreScreen: row.exploreScreen as String?,
      ruleExplore: _parseExploreRule(row.ruleExplore as String?),
      searchUrl: row.searchUrl as String?,
      ruleSearch: _parseSearchRule(row.ruleSearch as String?),
      ruleBookInfo: _parseBookInfoRule(row.ruleBookInfo as String?),
      ruleToc: _parseTocRule(row.ruleToc as String?),
      ruleContent: _parseContentRule(row.ruleContent as String?),
      ruleReview: _parseReviewRule(row.ruleReview as String?),
      mainJs: row.mainJs as String?,
      eventListener: (row.eventListener as int? ?? 0) != 0,
      customButton: (row.customButton as int? ?? 0) != 0,
    );
  }

  /// 将 BookSource 实体转换为 Drift Companion
  BookSourcesCompanion _bookSourceToCompanion(bs.BookSource bookSource) {
    return BookSourcesCompanion(
      bookSourceUrl: Value(bookSource.bookSourceUrl),
      bookSourceName: Value(bookSource.bookSourceName),
      bookSourceGroup: Value(bookSource.bookSourceGroup),
      bookSourceType: Value(bookSource.bookSourceType),
      bookUrlPattern: Value(bookSource.bookUrlPattern),
      customOrder: Value(bookSource.customOrder),
      enabled: Value(bookSource.enabled ? 1 : 0),
      enabledExplore: Value(bookSource.enabledExplore ? 1 : 0),
      jsLib: Value(bookSource.jsLib),
      enabledCookieJar: Value(
        bookSource.enabledCookieJar ? 1 : 0,
      ), // bool -> int
      concurrentRate: Value(bookSource.concurrentRate),
      header: Value(bookSource.header),
      loginUrl: Value(bookSource.loginUrl),
      loginUi: Value(bookSource.loginUi),
      loginCheckJs: Value(bookSource.loginCheckJs),
      coverDecodeJs: Value(bookSource.coverDecodeJs),
      bookSourceComment: Value(bookSource.bookSourceComment),
      variableComment: Value(bookSource.variableComment),
      lastUpdateTime: Value(bookSource.lastUpdateTime),
      respondTime: Value(bookSource.respondTime),
      weight: Value(bookSource.weight),
      exploreUrl: Value(bookSource.exploreUrl),
      exploreScreen: Value(bookSource.exploreScreen),
      ruleExplore: Value(_serializeExploreRule(bookSource.ruleExplore)),
      searchUrl: Value(bookSource.searchUrl),
      ruleSearch: Value(_serializeSearchRule(bookSource.ruleSearch)),
      ruleBookInfo: Value(_serializeBookInfoRule(bookSource.ruleBookInfo)),
      ruleToc: Value(_serializeTocRule(bookSource.ruleToc)),
      ruleContent: Value(_serializeContentRule(bookSource.ruleContent)),
      ruleReview: Value(_serializeReviewRule(bookSource.ruleReview)),
      mainJs: Value(bookSource.mainJs),
      eventListener: Value(bookSource.eventListener ? 1 : 0),
      customButton: Value(bookSource.customButton ? 1 : 0),
    );
  }
}
