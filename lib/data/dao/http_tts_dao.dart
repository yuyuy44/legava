/// HttpTTSDao - 使用 Drift ORM 实现
///
/// 对应原项目的 HttpTTSDao.kt
library;

import 'package:drift/drift.dart';

import '../app_database_schema.dart';
import '../entities/http_tts.dart' as ht;

part 'http_tts_dao.g.dart';

/// HttpTTSDao 使用 Drift 实现
@DriftAccessor(tables: [HttpTTS])
class HttpTTSDao extends DatabaseAccessor<AppDatabase> with _$HttpTTSDaoMixin {
  HttpTTSDao(super.db);

  // ==================== 查询方法 ====================

  /// 获取所有 HTTP TTS（对应原项目 val all）
  ///
  /// 对应原项目 HttpTTSDao.kt Line 11:
  /// @get:Query("select * from httpTTS order by name")
  /// val all: List< HttpTTS >
  Future<List<ht.HttpTTS>> get all async {
    // 对应原项目 HttpTTSDao.kt Line 10-11
    // select * from httpTTS order by name
    final rows = await (select(
      httpTTS,
    )..orderBy([(t) => OrderingTerm.asc(t.name)])).get();
    return rows.map((row) => _mapToHttpTTS(row)).toList();
  }

  /// 流式获取所有 HTTP TTS（对应原项目 flowAll）
  Stream<List<ht.HttpTTS>> flowAll() {
    // 对应原项目 HttpTTSDao.kt Line 13-14
    // select * from httpTTS order by name
    return (select(httpTTS)..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .watch()
        .map((rows) => rows.map((row) => _mapToHttpTTS(row)).toList());
  }

  /// 获取 HTTP TTS 数量
  ///对应原项目 HttpTTSDao.kt - val count:Int
  Future<int> get count async {
    final result = await customSelect(
      'SELECT COUNT(*) as count FROM http_t_t_s',
      readsFrom: {httpTTS},
    ).getSingleOrNull();

    return result?.data['count'] as int? ?? 0;
  }

  /// 根据 ID 获取 HTTP TTS（对应原项目 get）
  Future<ht.HttpTTS?> get(int id) async {
    // 对应原项目 HttpTTSDao.kt Line 19-20
    // select * from httpTTS where id = :id
    final row = await (select(
      httpTTS,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    return row != null ? _mapToHttpTTS(row) : null;
  }

  /// 根据 ID 获取名称（对应原项目 getName）
  Future<String?> getName(int id) async {
    // 对应原项目 HttpTTSDao.kt Line 22-23
    // select name from httpTTS where id = :id
    final result = await customSelect(
      'SELECT name FROM http_t_t_s WHERE id = ? LIMIT 1',
      variables: [Variable.withInt(id)],
      readsFrom: {httpTTS},
    ).getSingleOrNull();

    if (result == null) {
      return null;
    }

    final name = result.data['name'];
    if (name is String) {
      return name;
    }
    return null;
  }

  // ==================== 插入/更新/删除方法 ====================

  /// 插入 HTTP TTS（对应原项目 insert）
  ///
  /// 支持单个插入和批量插入：
  /// - 单个插入：insertHttpTTS(tts: tts1)
  /// - 批量插入：insertHttpTTS(ttsList: [tts1, tts2])
  /// - 同时传入：insertHttpTTS(tts: t1, ttsList: [t2, t3]) - 都执行
  ///
  /// 冲突策略对齐原项目 @Insert(onConflict = OnConflictStrategy.REPLACE)（L25-26）:
  /// 单条和批量均使用 insertOrReplace，确保行为一致。
  Future<void> insertHttpTTS({
    ht.HttpTTS? tts,
    List<ht.HttpTTS>? ttsList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Insert + vararg）
    await transaction(() async {
      if (tts != null) {
        await into(
          httpTTS,
        ).insert(_httpTTSToCompanion(tts), mode: InsertMode.insertOrReplace);
      }

      if (ttsList != null && ttsList.isNotEmpty) {
        await batch((b) {
          b.insertAll(
            httpTTS,
            ttsList.map((item) => _httpTTSToCompanion(item)).toList(),
            mode: InsertMode.insertOrReplace,
          );
        });
      }
    });
  }

  /// 删除 HTTP TTS（对应原项目 delete）
  ///
  /// 支持单个删除和批量删除：
  /// - 单个删除：deleteHttpTTS(tts: tts1)
  /// - 批量删除：deleteHttpTTS(ttsList: [tts1, tts2])
  /// - 同时传入：deleteHttpTTS(tts: t1, ttsList: [t2, t3]) - 都执行
  Future<void> deleteHttpTTS({
    ht.HttpTTS? tts,
    List<ht.HttpTTS>? ttsList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Delete + vararg）
    await transaction(() async {
      if (tts != null) {
        await (delete(httpTTS)..where((tbl) => tbl.id.equals(tts.id))).go();
      }

      if (ttsList != null && ttsList.isNotEmpty) {
        await batch((b) {
          for (final item in ttsList) {
            b.delete(httpTTS, _httpTTSToCompanion(item));
          }
        });
      }
    });
  }

  /// 更新 HTTP TTS（对应原项目 update）
  ///
  /// 支持单个更新和批量更新：
  /// - 单个更新：updateHttpTTS(tts: tts1)
  /// - 批量更新：updateHttpTTS(ttsList: [tts1, tts2])
  /// - 同时传入：updateHttpTTS(tts: t1, ttsList: [t2, t3]) - 都执行
  Future<void> updateHttpTTS({
    ht.HttpTTS? tts,
    List<ht.HttpTTS>? ttsList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Update + vararg）
    await transaction(() async {
      if (tts != null) {
        await (update(httpTTS)..where((tbl) => tbl.id.equals(tts.id))).write(
          _httpTTSToCompanion(tts),
        );
      }

      if (ttsList != null && ttsList.isNotEmpty) {
        await batch((b) {
          for (final item in ttsList) {
            b.update(
              httpTTS,
              _httpTTSToCompanion(item),
              where: (tbl) => tbl.id.equals(item.id),
            );
          }
        });
      }
    });
  }

  /// 删除默认 HTTP TTS（对应原项目 deleteDefault）
  ///
  /// 删除条件：id < 0
  Future<void> deleteDefault() async {
    // 对应原项目 HttpTTSDao.kt Line 34-35
    // delete from httpTTS where id < 0
    await (delete(httpTTS)..where((t) => t.id.isSmallerThanValue(0))).go();
  }

  // ==================== 数据映射方法 ====================

  /// 将 Drift 行数据映射到 HttpTTS 实体
  ht.HttpTTS _mapToHttpTTS(dynamic row) {
    // 安全提取字段值，避免使用 as 强制转换
    final id = row.id;
    final name = row.name;
    final url = row.url;
    final contentType = row.contentType;
    final concurrentRate = row.concurrentRate;
    final loginUrl = row.loginUrl;
    final loginUi = row.loginUi;
    final header = row.header;
    final jsLib = row.jsLib;
    final enabledCookieJarRaw = row.enabledCookieJar;
    final loginCheckJs = row.loginCheckJs;
    final lastUpdateTime = row.lastUpdateTime;

    return ht.HttpTTS(
      id: id is int ? id : 0,
      name: name is String ? name : '',
      url: url is String ? url : '',
      contentType: contentType is String ? contentType : null,
      concurrentRate: concurrentRate is String ? concurrentRate : null,
      loginUrl: loginUrl is String ? loginUrl : null,
      loginUi: loginUi is String ? loginUi : null,
      header: header is String ? header : null,
      jsLib: jsLib is String ? jsLib : null,
      enabledCookieJar: enabledCookieJarRaw is int
          ? enabledCookieJarRaw == 1
          : false,
      loginCheckJs: loginCheckJs is String ? loginCheckJs : null,
      lastUpdateTime: lastUpdateTime is int ? lastUpdateTime : 0,
    );
  }

  /// 将 HttpTTS 实体转换为 Drift Companion
  HttpTTSCompanion _httpTTSToCompanion(ht.HttpTTS httpTTS) {
    return HttpTTSCompanion(
      id: Value(httpTTS.id),
      name: Value(httpTTS.name),
      url: Value(httpTTS.url),
      contentType: Value(httpTTS.contentType),
      concurrentRate: Value(httpTTS.concurrentRate),
      loginUrl: Value(httpTTS.loginUrl),
      loginUi: Value(httpTTS.loginUi),
      header: Value(httpTTS.header),
      jsLib: Value(httpTTS.jsLib),
      enabledCookieJar: Value(httpTTS.enabledCookieJar ? 1 : 0),
      loginCheckJs: Value(httpTTS.loginCheckJs),
      lastUpdateTime: Value(httpTTS.lastUpdateTime),
    );
  }
}
