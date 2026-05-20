/// KeyboardAssistsDao - 使用 Drift ORM 实现
///
/// 对应原项目的 KeyboardAssistsDao.kt
library;

import 'package:drift/drift.dart';
import '../app_database_schema.dart';
import '../entities/keyboard_assist.dart' as ka;

part 'keyboard_assists_dao.g.dart';

/// KeyboardAssistsDao 使用 Drift 实现
@DriftAccessor(tables: [KeyboardAssists])
class KeyboardAssistsDao extends DatabaseAccessor<AppDatabase>
    with _$KeyboardAssistsDaoMixin {
  KeyboardAssistsDao(super.db);

  // ==================== 查询方法 ====================

  /// 获取所有键盘辅助（对应原项目 all）
  Future<List<ka.KeyboardAssist>> getAll() async {
    // 对应原项目 KeyboardAssistsDao.kt Line 10-11
    // select * from keyboardAssists order by serialNo
    final rows = await (select(
      keyboardAssists,
    )..orderBy([(t) => OrderingTerm.asc(t.serialNo)])).get();
    return rows.map((row) => _mapToKeyboardAssist(row)).toList();
  }

  /// 获取所有键盘辅助（getter 版本，对应原项目 val all）
  ///
  /// 对应原项目 KeyboardAssistsDao.kt Line 11:
  /// @get:Query("select * from keyboardAssists order by serialNo")
  /// val all: List<KeyboardAssist>
  Future<List<ka.KeyboardAssist>> get all => getAll();

  /// 根据类型获取键盘辅助（对应原项目 getByType）
  Future<List<ka.KeyboardAssist>> getByType(int type) async {
    // 对应原项目 KeyboardAssistsDao.kt Line 13-14
    // select * from keyboardAssists where type = :type order by serialNo
    final rows =
        await (select(keyboardAssists)
              ..where((t) => t.type.equals(type))
              ..orderBy([(t) => OrderingTerm.asc(t.serialNo)]))
            .get();
    return rows.map((row) => _mapToKeyboardAssist(row)).toList();
  }

  /// 流式获取所有键盘辅助（对应原项目 flowAll）
  Stream<List<ka.KeyboardAssist>> flowAll() {
    // 对应原项目 KeyboardAssistsDao.kt Line 16-17
    // select * from keyboardAssists order by serialNo
    return (select(keyboardAssists)
          ..orderBy([(t) => OrderingTerm.asc(t.serialNo)]))
        .watch()
        .map((rows) => rows.map((row) => _mapToKeyboardAssist(row)).toList());
  }

  /// 流式根据类型获取键盘辅助（对应原项目 flowByType）
  Stream<List<ka.KeyboardAssist>> flowByType(int type) {
    // 对应原项目 KeyboardAssistsDao.kt Line 19-20
    // select * from keyboardAssists where type = :type order by serialNo
    return (select(keyboardAssists)
          ..where((t) => t.type.equals(type))
          ..orderBy([(t) => OrderingTerm.asc(t.serialNo)]))
        .watch()
        .map((rows) => rows.map((row) => _mapToKeyboardAssist(row)).toList());
  }

  /// 获取最大序号（对应原项目 maxSerialNo）
  Future<int> getMaxSerialNo() async {
    // 对应原项目 KeyboardAssistsDao.kt Line 22-23
    // select max(serialNo) from keyboardAssists order by serialNo
    final result = await customSelect(
      'SELECT MAX(serialNo) as maxSerialNo FROM keyboardAssists',
      readsFrom: {keyboardAssists},
    ).getSingleOrNull();

    return result?.data['maxSerialNo'] as int? ?? 0;
  }

  // ==================== 插入/更新/删除方法 ====================

  /// 插入键盘辅助（对应原项目 insert）
  ///
  /// 支持单个插入和批量插入：
  /// - 单个插入：insertKeyboardAssist(assist: assist1)
  /// - 批量插入：insertKeyboardAssist(assistList: [assist1, assist2])
  /// - 同时传入：insertKeyboardAssist(assist: a1, assistList: [a2, a3]) - 都执行
  Future<void> insertKeyboardAssist({
    ka.KeyboardAssist? assist,
    List<ka.KeyboardAssist>? assistList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Insert + vararg）
    await transaction(() async {
      if (assist != null) {
        await into(keyboardAssists).insert(
          _keyboardAssistToCompanion(assist),
          mode: InsertMode.insertOrReplace,
        );
      }

      if (assistList != null && assistList.isNotEmpty) {
        for (final item in assistList) {
          await into(keyboardAssists).insert(
            _keyboardAssistToCompanion(item),
            mode: InsertMode.insertOrReplace,
          );
        }
      }
    });
  }

  /// 更新键盘辅助（对应原项目 update）
  ///
  /// 支持单个更新和批量更新：
  /// - 单个更新：updateKeyboardAssist(assist: assist1)
  /// - 批量更新：updateKeyboardAssist(assistList: [assist1, assist2])
  /// - 同时传入：updateKeyboardAssist(assist: a1, assistList: [a2, a3]) - 都执行
  Future<void> updateKeyboardAssist({
    ka.KeyboardAssist? assist,
    List<ka.KeyboardAssist>? assistList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Update + vararg）
    await transaction(() async {
      if (assist != null) {
        await (update(keyboardAssists)..where(
              (tbl) =>
                  tbl.type.equals(assist.type) & tbl.key.equals(assist.key),
            ))
            .write(_keyboardAssistToCompanion(assist));
      }

      if (assistList != null && assistList.isNotEmpty) {
        for (final item in assistList) {
          await (update(keyboardAssists)..where(
                (tbl) => tbl.type.equals(item.type) & tbl.key.equals(item.key),
              ))
              .write(_keyboardAssistToCompanion(item));
        }
      }
    });
  }

  /// 删除键盘辅助（对应原项目 delete）
  ///
  /// 支持单个删除和批量删除：
  /// - 单个删除：deleteKeyboardAssist(assist: assist1)
  /// - 批量删除：deleteKeyboardAssist(assistList: [assist1, assist2])
  /// - 同时传入：deleteKeyboardAssist(assist: a1, assistList: [a2, a3]) - 都执行
  Future<void> deleteKeyboardAssist({
    ka.KeyboardAssist? assist,
    List<ka.KeyboardAssist>? assistList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Delete + vararg）
    await transaction(() async {
      if (assist != null) {
        await (delete(keyboardAssists)..where(
              (tbl) =>
                  tbl.type.equals(assist.type) & tbl.key.equals(assist.key),
            ))
            .go();
      }

      if (assistList != null && assistList.isNotEmpty) {
        for (final item in assistList) {
          await (delete(keyboardAssists)..where(
                (tbl) => tbl.type.equals(item.type) & tbl.key.equals(item.key),
              ))
              .go();
        }
      }
    });
  }

  // ==================== 数据映射方法 ====================

  /// 将 Drift 行数据映射到 KeyboardAssist 实体
  ka.KeyboardAssist _mapToKeyboardAssist(dynamic row) {
    // 安全提取字段值，避免使用 as 强制转换
    final type = row.type;
    final key = row.key;
    final value = row.value;
    final serialNo = row.serialNo;

    return ka.KeyboardAssist(
      type: type is int ? type : 0,
      key: key is String ? key : '',
      value: value is String ? value : '',
      serialNo: serialNo is int ? serialNo : 0,
    );
  }

  /// 将 KeyboardAssist 实体转换为 Drift Companion
  KeyboardAssistsCompanion _keyboardAssistToCompanion(
    ka.KeyboardAssist assist,
  ) {
    return KeyboardAssistsCompanion(
      type: Value(assist.type),
      key: Value(assist.key),
      value: Value(assist.value),
      serialNo: Value(assist.serialNo),
    );
  }
}
