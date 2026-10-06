/// CookieDao - 使用 Drift ORM 实现
///
/// 对应原项目的 CookieDao.kt
library;

import 'package:drift/drift.dart';
import '../app_database_schema.dart';
import '../entities/cookie.dart';

part 'cookie_dao.g.dart';

/// CookieDao 使用 Drift 实现
@DriftAccessor(tables: [Cookies])
class CookieDao extends DatabaseAccessor<AppDatabase> with _$CookieDaoMixin {
  CookieDao(super.db);

  // ==================== 查询方法 ====================

  /// 根据 URL 获取 Cookie（对应原项目 get）
  Future<Cookie?> get(String url) async {
    // 对应原项目 CookieDao.kt Line 9-10
    // SELECT * FROM cookies Where url = :url
    final row = await (select(
      cookies,
    )..where((t) => t.url.equals(url))).getSingleOrNull();
    return row != null ? _mapToCookie(row) : null;
  }

  /// 获取 OkHttp Cookies（对应原项目 getOkHttpCookies）
  ///
  /// 查询条件：url 包含 '|' 字符
  Future<List<Cookie>> getOkHttpCookies() async {
    // 对应原项目 CookieDao.kt Line 12-13
    // select * from cookies where url like '%|%'
    final rows = await (select(cookies)..where((t) => t.url.like('%|%'))).get();
    return rows.map((row) => _mapToCookie(row)).toList();
  }

  /// 获取全部 Cookie（备份用）
  ///
  /// [getOkHttpCookies] 只取 url 含 '|' 的 OkHttp 记录，是子集，
  /// 不能用于备份——否则恢复后非 OkHttp 的 Cookie 会丢失。
  Future<List<Cookie>> all() async {
    final rows = await select(cookies).get();
    return rows.map((row) => _mapToCookie(row)).toList();
  }

  // ==================== 插入/更新/删除方法 ====================

  /// 插入 Cookie（对应原项目 insert）
  ///
  /// 支持单个插入和批量插入：
  /// - 单个插入：insertCookie(cookie: cookie1)
  /// - 批量插入：insertCookie(cookieList: [cookie1, cookie2])
  /// - 同时传入：insertCookie(cookie: c1, cookieList: [c2, c3]) - 都执行
  Future<void> insertCookie({
    Cookie? cookie,
    List<Cookie>? cookieList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Insert + vararg）
    await transaction(() async {
      if (cookie != null) {
        await into(
          cookies,
        ).insert(_cookieToCompanion(cookie), mode: InsertMode.insertOrReplace);
      }

      if (cookieList != null && cookieList.isNotEmpty) {
        await batch((b) {
          b.insertAllOnConflictUpdate(
            cookies,
            cookieList.map((c) => _cookieToCompanion(c)).toList(),
          );
        });
      }
    });
  }

  /// 更新 Cookie（对应原项目 update）
  ///
  /// 支持单个更新和批量更新：
  /// - 单个更新：updateCookie(cookie: cookie1)
  /// - 批量更新：updateCookie(cookieList: [cookie1, cookie2])
  /// - 同时传入：updateCookie(cookie: c1, cookieList: [c2, c3]) - 都执行
  Future<void> updateCookie({
    Cookie? cookie,
    List<Cookie>? cookieList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Update + vararg）
    await transaction(() async {
      if (cookie != null) {
        await (update(cookies)..where((tbl) => tbl.url.equals(cookie.url)))
            .write(_cookieToCompanion(cookie));
      }

      if (cookieList != null && cookieList.isNotEmpty) {
        await batch((b) {
          for (final c in cookieList) {
            b.update(
              cookies,
              _cookieToCompanion(c),
              where: (tbl) => tbl.url.equals(c.url),
            );
          }
        });
      }
    });
  }

  /// 根据 URL 删除 Cookie（对应原项目 delete）
  Future<void> deleteByUrl(String url) async {
    // 对应原项目 CookieDao.kt Line 21-22
    // delete from cookies where url = :url
    await (delete(cookies)..where((t) => t.url.equals(url))).go();
  }

  /// 删除 OkHttp Cookies（对应原项目 deleteOkHttp）
  ///
  /// 删除条件：url 包含 '|' 字符
  Future<void> deleteOkHttp() async {
    // 对应原项目 CookieDao.kt Line 24-25
    // delete from cookies where url like '%|%'
    await (delete(cookies)..where((t) => t.url.like('%|%'))).go();
  }

  // ==================== 数据映射方法 ====================

  /// 将 Drift 行数据映射到 Cookie 实体
  Cookie _mapToCookie(dynamic row) {
    return Cookie(url: row.url as String, cookie: row.cookie as String);
  }

  /// 将 Cookie 实体转换为 Drift Companion
  CookiesCompanion _cookieToCompanion(Cookie cookie) {
    return CookiesCompanion(
      url: Value(cookie.url),
      cookie: Value(cookie.cookie),
    );
  }
}
