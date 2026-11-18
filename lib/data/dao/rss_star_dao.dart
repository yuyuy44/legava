/// RssStarDao - 使用 Drift ORM 实现
///
/// 对应原项目的 RssStarDao.kt
library;

import 'dart:async';
import 'package:drift/drift.dart';
import '../app_database_schema.dart';
import '../entities/rss_star.dart' as rs;

part 'rss_star_dao.g.dart';

/// RssStarDao 使用 Drift 实现
@DriftAccessor(tables: [RssStars])
class RssStarDao extends DatabaseAccessor<AppDatabase> with _$RssStarDaoMixin {
  RssStarDao(super.db);

  // ==================== 查询方法 ====================

  /// 获取所有 RSS 收藏（按 starTime 降序）（对应原项目 val all）
  ///
  /// 对应原项目 RssStarDao.kt Line 11:
  /// @get:Query("select * from rssStars order by starTime desc")
  /// val all: List< RssStar >
  Future<List<rs.RssStar>> get all async {
    final rows = await (select(
      rssStars,
    )..orderBy([(t) => OrderingTerm.desc(t.starTime)])).get();
    return rows.map((row) => _mapToRssStar(row)).toList();
  }

  /// 流式获取所有分组（对应原项目 flowGroups）
  Stream<List<String>> flowGroups() {
    // 对应原项目 RssStarDao.kt Line 13-14
    // select `group` from rssStars group by `group` order by `group`
    final query = customSelect(
      'SELECT DISTINCT "group" FROM rssStars ORDER BY "group"',
      readsFrom: {rssStars},
    );

    return query.watch().map((rows) {
      return rows.map((row) => row.data['group'] as String).toList();
    });
  }

  /// 流式获取指定分组的 RSS 收藏（对应原项目 flowByGroup）
  Stream<List<rs.RssStar>> flowByGroup(String group) {
    // 对应原项目 RssStarDao.kt Line 16-17
    // select * from rssStars where `group` = :group order by starTime desc
    final query = customSelect(
      'SELECT * FROM rssStars WHERE "group" = ? ORDER BY star_time DESC',
      variables: [Variable.withString(group)],
      readsFrom: {rssStars},
    );

    return query.watch().map((rows) {
      return rows.map((row) => _mapRowToRssStar(row)).toList();
    });
  }

  /// 根据 origin 和 link 获取 RSS 收藏（对应原项目 get）
  Future<rs.RssStar?> get(String origin, String link) async {
    // 对应原项目 RssStarDao.kt Line 19-20
    // select * from rssStars where origin = :origin and link = :link
    final row =
        await (select(rssStars)
              ..where((t) => t.origin.equals(origin) & t.link.equals(link)))
            .getSingleOrNull();

    if (row == null) {
      return null;
    }

    return _mapToRssStar(row);
  }

  /// 流式获取所有 RSS 收藏（对应原项目 liveAll）
  Stream<List<rs.RssStar>> liveAll() {
    // 对应原项目 RssStarDao.kt Line 22-23
    // select * from rssStars order by starTime desc
    return (select(rssStars)..orderBy([(t) => OrderingTerm.desc(t.starTime)]))
        .watch()
        .map((rows) => rows.map((row) => _mapToRssStar(row)).toList());
  }

  // ==================== 插入/更新/删除方法 ====================

  /// 插入 RSS 收藏（对应原项目 insert）
  ///
  /// 支持单个插入和批量插入，冲突时替换：
  /// - 单个插入：insertRssStar(star: star1)
  /// - 批量插入：insertRssStar(starList: [star1, star2])
  /// - 同时传入：insertRssStar(star: s1, starList: [s2, s3]) - 都执行
  Future<void> insertRssStar({
    rs.RssStar? star,
    List<rs.RssStar>? starList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Insert + vararg + REPLACE）
    await transaction(() async {
      if (star != null) {
        await into(
          rssStars,
        ).insert(_rssStarToCompanion(star), mode: InsertMode.insertOrReplace);
      }

      if (starList != null && starList.isNotEmpty) {
        await batch((b) {
          b.insertAllOnConflictUpdate(
            rssStars,
            starList.map((item) => _rssStarToCompanion(item)).toList(),
          );
        });
      }
    });
  }

  /// 更新 RSS 收藏（对应原项目 update）
  ///
  /// 支持单个更新和批量更新：
  /// - 单个更新：updateRssStar(star: star1)
  /// - 批量更新：updateRssStar(starList: [star1, star2])
  /// - 同时传入：updateRssStar(star: s1, starList: [s2, s3]) - 都执行
  Future<void> updateRssStar({
    rs.RssStar? star,
    List<rs.RssStar>? starList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Update + vararg）
    await transaction(() async {
      if (star != null) {
        await (update(rssStars)
              ..where((t) => t.origin.equals(star.origin) & t.link.equals(star.link)))
            .write(_rssStarToCompanion(star));
      }

      if (starList != null && starList.isNotEmpty) {
        await batch((b) {
          for (final item in starList) {
            b.update(
              rssStars,
              _rssStarToCompanion(item),
              where: (tbl) => tbl.origin.equals(item.origin) & tbl.link.equals(item.link),
            );
          }
        });
      }
    });
  }

  /// 更新源的 origin（对应原项目 updateOrigin）
  Future<void> updateOrigin(String origin, String oldOrigin) async {
    // 对应原项目 RssStarDao.kt Line 31-32
    // update rssStars set origin = :origin where origin = :oldOrigin
    await (update(rssStars)..where((t) => t.origin.equals(oldOrigin))).write(
      RssStarsCompanion(origin: Value(origin)),
    );
  }

  /// 删除 RSS 收藏（对应原项目 delete）
  ///
  /// 支持三种删除方式：
  /// - 单参数：deleteRssStar(origin: '源URL') → 删除指定源的所有收藏
  /// - 双参数：deleteRssStar(origin: '源URL', link: '链接') → 删除指定收藏
  /// - 分组删除：deleteRssStar(group: '分组名') → 删除指定分组的所有收藏
  Future<void> deleteRssStar({
    String? origin,
    String? link,
    String? group,
  }) async {
    if (group != null) {
      // 删除指定分组的所有收藏
      // 对应原项目 RssStarDao.kt Line 40-41
      // delete from rssStars where `group` = :group
      await (delete(rssStars)..where((t) => t.group.equals(group))).go();
    } else if (origin != null && link != null) {
      // 删除指定收藏
      // 对应原项目 RssStarDao.kt Line 37-38
      // delete from rssStars where origin = :origin and link = :link
      await (delete(
        rssStars,
      )..where((t) => t.origin.equals(origin) & t.link.equals(link))).go();
    } else if (origin != null) {
      // 删除指定源的所有收藏
      // 对应原项目 RssStarDao.kt Line 34-35
      // delete from rssStars where origin = :origin
      await (delete(rssStars)..where((t) => t.origin.equals(origin))).go();
    }
  }

  /// 删除所有收藏（对应原项目 deleteAll）
  Future<void> deleteAll() async {
    // 对应原项目 RssStarDao.kt Line 43-44
    // delete from rssStars
    await delete(rssStars).go();
  }

  /// 根据分组删除收藏（对应原项目 deleteByGroup）
  ///
  /// 对应原项目 RssStarDao.kt Line 41:
  /// @Query("delete from rssStars where `group` = :group")
  /// fun deleteByGroup(group: String)
  Future<void> deleteByGroup(String group) async {
    await (delete(rssStars)..where((t) => t.group.equals(group))).go();
  }

  // ==================== 辅助方法 ====================

  /// 将 Drift 行数据映射到 RssStar 实体
  rs.RssStar _mapToRssStar(dynamic row) {
    // 安全提取字段值，避免使用 as 强制转换
    final origin = row.origin;
    final sort = row.sort;
    final title = row.title;
    final starTime = row.starTime;
    final link = row.link;
    final pubDate = row.pubDate;
    final description = row.description;
    final content = row.content;
    final image = row.image;
    final group = row.group;
    final variable = row.variable;
    final type = row.type;
    final durPos = row.durPos;

    return rs.RssStar(
      origin: origin is String ? origin : '',
      sort: sort is String ? sort : '',
      title: title is String ? title : '',
      starTime: starTime is int ? starTime : 0,
      link: link is String ? link : '',
      pubDate: pubDate is String ? pubDate : null,
      description: description is String ? description : null,
      content: content is String ? content : null,
      image: image is String ? image : null,
      group: group is String ? group : '默认分组',
      variable: variable is String ? variable : null,
      type: type is int ? type : 0,
      durPos: durPos is int ? durPos : 0,
    );
  }

  /// 将自定义查询行数据映射到 RssStar 实体
  rs.RssStar _mapRowToRssStar(dynamic row) {
    return rs.RssStar(
      origin: row.data['origin'] as String? ?? '',
      sort: row.data['sort'] as String? ?? '',
      title: row.data['title'] as String? ?? '',
      starTime: row.data['star_time'] as int? ?? 0,
      link: row.data['link'] as String? ?? '',
      pubDate: row.data['pub_date'] as String?,
      description: row.data['description'] as String?,
      content: row.data['content'] as String?,
      image: row.data['image'] as String?,
      group: row.data['group'] as String? ?? '默认分组',
      variable: row.data['variable'] as String?,
      type: row.data['type'] as int? ?? 0,
      durPos: row.data['dur_pos'] as int? ?? 0,
    );
  }

  /// 将 RssStar 实体转换为 Drift Companion
  RssStarsCompanion _rssStarToCompanion(rs.RssStar star) {
    return RssStarsCompanion(
      origin: Value(star.origin),
      sort: Value(star.sort),
      title: Value(star.title),
      starTime: Value(star.starTime),
      link: Value(star.link),
      pubDate: Value(star.pubDate),
      description: Value(star.description),
      content: Value(star.content),
      image: Value(star.image),
      group: Value(star.group),
      variable: Value(star.variable),
      type: Value(star.type),
      durPos: Value(star.durPos),
    );
  }
}
