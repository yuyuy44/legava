/// ServerDao - 使用 Drift ORM 实现
///
/// 对应原项目的 ServerDao.kt
library;

import 'dart:async';
import 'package:drift/drift.dart';
import '../app_database_schema.dart';
import '../entities/server.dart' as s;

part 'server_dao.g.dart';

/// ServerDao 使用 Drift 实现
@DriftAccessor(tables: [Servers])
class ServerDao extends DatabaseAccessor<AppDatabase> with _$ServerDaoMixin {
  ServerDao(super.db);

  // ==================== 查询方法 ====================

  /// 流式获取所有服务器配置（按 sortNumber 排序）（对应原项目 observeAll）
  Stream<List<s.Server>> observeAll() {
    // 对应原项目 ServerDao.kt Line 10-11
    // select * from servers order by sortNumber
    return (select(servers)..orderBy([(t) => OrderingTerm.asc(t.sortNumber)]))
        .watch()
        .map((rows) => rows.map((row) => _mapToServer(row)).toList());
  }

  /// 获取所有服务器配置（按 sortNumber 排序）（对应原项目 val all）
  ///
  /// 对应原项目 ServerDao.kt Line 14:
  /// @get:Query("select * from servers order by sortNumber")
  /// val all: List< Server >
  Future<List<s.Server>> get all async {
    // 对应原项目 ServerDao.kt Line 13-14
    // select * from servers order by sortNumber
    final rows = await (select(
      servers,
    )..orderBy([(t) => OrderingTerm.asc(t.sortNumber)])).get();
    return rows.map((row) => _mapToServer(row)).toList();
  }

  /// 根据 ID 获取服务器配置（对应原项目 get）
  Future<s.Server?> get(int id) async {
    // 对应原项目 ServerDao.kt Line 16-17
    // select * from servers where id = :id
    final row = await (select(
      servers,
    )..where((t) => t.id.equals(id))).getSingleOrNull();

    if (row == null) {
      return null;
    }

    return _mapToServer(row);
  }

  // ==================== 插入/更新/删除方法 ====================

  /// 插入服务器配置（对应原项目 insert）
  ///
  /// 支持单个插入和批量插入，冲突时替换：
  /// - 单个插入：insertServer(server: server1)
  /// - 批量插入：insertServer(serverList: [server1, server2])
  /// - 同时传入：insertServer(server: s1, serverList: [s2, s3]) - 都执行
  Future<void> insertServer({
    s.Server? server,
    List<s.Server>? serverList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Insert + vararg + REPLACE）
    await transaction(() async {
      if (server != null) {
        await into(
          servers,
        ).insert(_serverToCompanion(server), mode: InsertMode.replace);
      }

      if (serverList != null && serverList.isNotEmpty) {
        await batch((b) {
          b.insertAll(
            servers,
            serverList.map((item) => _serverToCompanion(item)).toList(),
            mode: InsertMode.replace,
          );
        });
      }
    });
  }

  /// 更新服务器配置（对应原项目 update）
  ///
  /// 支持单个更新和批量更新，冲突时替换：
  /// - 单个更新：updateServer(server: server1)
  /// - 批量更新：updateServer(serverList: [server1, server2])
  /// - 同时传入：updateServer(server: s1, serverList: [s2, s3]) - 都执行
  Future<void> updateServer({
    s.Server? server,
    List<s.Server>? serverList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Update + vararg + REPLACE）
    await transaction(() async {
      if (server != null) {
        await update(servers).replace(_serverToCompanion(server));
      }

      if (serverList != null && serverList.isNotEmpty) {
        await batch((b) {
          for (final item in serverList) {
            b.replace(servers, _serverToCompanion(item));
          }
        });
      }
    });
  }

  /// 删除服务器配置（对应原项目 delete）
  ///
  /// 支持单个删除和批量删除：
  /// - 单个删除：deleteServer(server: server1)
  /// - 批量删除：deleteServer(serverList: [server1, server2])
  /// - 同时传入：deleteServer(server: s1, serverList: [s2, s3]) - 都执行
  Future<void> deleteServer({
    s.Server? server,
    List<s.Server>? serverList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Delete + vararg）
    await transaction(() async {
      if (server != null) {
        await (delete(servers)..where((t) => t.id.equals(server.id))).go();
      }

      if (serverList != null && serverList.isNotEmpty) {
        await batch((b) {
          for (final item in serverList) {
            b.delete(servers, _serverToCompanion(item));
          }
        });
      }
    });
  }

  /// 根据 ID 删除服务器配置（对应原项目 delete(id)）
  Future<void> deleteById(int id) async {
    // 对应原项目 ServerDao.kt Line 28-29
    // delete from servers where id = :id
    await (delete(servers)..where((t) => t.id.equals(id))).go();
  }

  /// 删除默认服务器配置（id < 0）（对应原项目 deleteDefault）
  Future<void> deleteDefault() async {
    // 对应原项目 ServerDao.kt Line 31-32
    // delete from servers where id < 0
    await (delete(servers)..where((t) => t.id.isSmallerThanValue(0))).go();
  }

  // ==================== 辅助方法 ====================

  /// 将 Drift 行数据映射到 Server 实体
  s.Server _mapToServer(dynamic row) {
    // 安全提取字段值，避免使用 as 强制转换
    final id = row.id;
    final name = row.name;
    final type = row.type;
    final config = row.config;
    final sortNumber = row.sortNumber;

    return s.Server(
      id: id is int ? id : DateTime.now().millisecondsSinceEpoch,
      name: name is String ? name : '',
      type: type is String ? int.tryParse(type) ?? 0 : 0,
      config: config is String ? config : null,
      sortNumber: sortNumber is int ? sortNumber : 0,
    );
  }

  /// 将 Server 实体转换为 Drift Companion
  ServersCompanion _serverToCompanion(s.Server server) {
    return ServersCompanion(
      id: Value(server.id),
      name: Value(server.name),
      type: Value(server.type.toString()),
      config: Value(server.config),
      sortNumber: Value(server.sortNumber),
    );
  }
}
