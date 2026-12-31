/// BookGroupDao - 使用 Drift ORM 实现
///
/// 对应原项目的 BookGroupDao.kt
library;

import 'package:drift/drift.dart';

import '../app_database_schema.dart';
import '../entities/book_group.dart' as bg;

part 'book_group_dao.g.dart';

/// BookGroupDao 使用 Drift 实现
@DriftAccessor(tables: [BookGroups, Books])
class BookGroupDao extends DatabaseAccessor<AppDatabase>
    with _$BookGroupDaoMixin {
  BookGroupDao(super.db);

  // ==================== 查询方法 ====================

  /// 根据 ID 获取分组（对应原项目 getByID）
  Future<bg.BookGroup?> getByID(int id) async {
    // 对应原项目 BookGroupDao.kt Line 17-18
    // select * from book_groups where groupId = :id
    final row = await (select(
      bookGroups,
    )..where((t) => t.groupId.equals(id))).getSingleOrNull();
    return row != null ? _mapToBookGroup(row) : null;
  }

  /// 根据名称获取分组（对应原项目 getByName）
  Future<bg.BookGroup?> getByName(String groupName) async {
    // 对应原项目 BookGroupDao.kt Line 20-21
    // select * from book_groups where groupName = :groupName
    final row = await (select(
      bookGroups,
    )..where((t) => t.groupName.equals(groupName))).getSingleOrNull();
    return row != null ? _mapToBookGroup(row) : null;
  }

  /// 流式获取所有分组（对应原项目 flowAll）
  Stream<List<bg.BookGroup>> flowAll() {
    // 对应原项目 BookGroupDao.kt Line 23-24
    // SELECT * FROM book_groups ORDER BY `order`
    return (select(bookGroups)..orderBy([(t) => OrderingTerm.asc(t.order)]))
        .watch()
        .map((rows) => rows.map((row) => _mapToBookGroup(row)).toList());
  }

  /// 流式获取可选分组（对应原项目 flowSelect）
  Stream<List<bg.BookGroup>> flowSelect() {
    // 对应原项目 BookGroupDao.kt Line 58-59
    // SELECT * FROM book_groups where groupId >= 0 ORDER BY `order`
    return (select(bookGroups)
          ..where((t) => t.groupId.isBiggerOrEqualValue(0))
          ..orderBy([(t) => OrderingTerm.asc(t.order)]))
        .watch()
        .map((rows) => rows.map((row) => _mapToBookGroup(row)).toList());
  }

  /// 获取所有分组（对应原项目 val all）
  ///
  /// 对应原项目 BookGroupDao.kt Line 68:
  /// @get:Query("SELECT * FROM book_groups ORDER BY `order`")
  /// val all: List< BookGroup >
  Future<List<bg.BookGroup>> get all async {
    // 对应原项目 BookGroupDao.kt Line 67-68
    // SELECT * FROM book_groups ORDER BY `order`
    final rows = await (select(
      bookGroups,
    )..orderBy([(t) => OrderingTerm.asc(t.order)])).get();
    return rows.map((row) => _mapToBookGroup(row)).toList();
  }

  /// 流式获取显示的分组列表（对应原项目 show）
  ///
  /// 这是一个复杂的查询，涉及多个条件判断和子查询
  /// 对应原项目 BookGroupDao.kt Line 26-56: `val show: LiveData<List<BookGroup>>`
  /// 注意：Drift 将驼峰命名转换为下划线命名，所以 groupId -> group_id
  /// 注意：group 是 SQLite 保留关键字，需要用反引号包裹
  /// BookType 常量：text=8, updateError=16, audio=32, local=256
  Stream<List<bg.BookGroup>> flowShow() {
    // 由于查询非常复杂，使用 customSelect 实现
    return customSelect(
      '''
      WITH const AS (
        SELECT COALESCE(SUM(group_id), 0) as sumGroupId
        FROM book_groups
        WHERE group_id > 0
      )
      SELECT book_groups.*
      FROM book_groups
      JOIN const
      WHERE show > 0
      AND (
        (group_id >= 0 AND EXISTS (
          SELECT 1 FROM books
          WHERE books.`group` & book_groups.group_id > 0
        ))
        OR group_id = -1
        OR (group_id = -2 AND EXISTS (
          SELECT 1 FROM books
          WHERE books.type & 256 > 0  -- BookType.local = 256
        ))
        OR (group_id = -3 AND EXISTS (
          SELECT 1 FROM books
          WHERE books.type & 32 > 0  -- BookType.audio = 32
        ))
        OR (group_id = -11 AND EXISTS (
          SELECT 1 FROM books
          WHERE books.type & 16 > 0  -- BookType.updateError = 16
        ))
        OR (group_id = -12 AND EXISTS (
          SELECT 1 FROM books
          WHERE books.type & 2048 > 0  -- BookType.importing = 2048
        ))
        OR (group_id = -13 AND EXISTS (
          SELECT 1 FROM books
          WHERE books.type & 4096 > 0  -- BookType.importFailed = 4096
        ))
        OR (group_id = -4 AND EXISTS (
          SELECT 1 FROM books
          WHERE books.type & 32 = 0  -- 不是音频
          AND books.type & 256 = 0   -- 不是本地
          AND const.sumGroupId & books.`group` = 0
        ))
        OR (group_id = -5 AND EXISTS (
          SELECT 1 FROM books
          WHERE books.type & 32 = 0  -- 不是音频
          AND books.type & 256 > 0   -- 是本地
          AND const.sumGroupId & books.`group` = 0
        ))
      )
      ORDER BY book_groups.`order`
      ''',
      readsFrom: {bookGroups, books},
    ).watch().map(
      (result) => result.map((row) => _mapToBookGroup(row)).toList(),
    );
  }

  /// 获取分组 ID 总和
  ///对应原项目 BookGroupDao.kt - val idsSum:Long
  /// 注意：Drift 将驼峰命名转换为下划线命名
  Future<int> get idsSum async {
    final result = await customSelect(
      'SELECT COALESCE(SUM(group_id), 0) as result FROM book_groups WHERE group_id >= 0',
      readsFrom: {bookGroups},
    ).getSingleOrNull();

    return result?.data['result'] as int? ?? 0;
  }

  /// 获取最大排序序号
  ///对应原项目 BookGroupDao.kt - val maxOrder:Int
  /// 注意：Drift 将驼峰命名转换为下划线命名
  Future<int?> get maxOrder async {
    final result = await customSelect(
      'SELECT MAX(`order`) as result FROM book_groups WHERE group_id >= 0',
      readsFrom: {bookGroups},
    ).getSingleOrNull();

    return result?.data['result'] as int?;
  }

  /// 检查是否可以添加分组
  ///对应原项目 BookGroupDao.kt - val canAddGroup:Boolean
  /// 注意：Drift 将驼峰命名转换为下划线命名
  Future<bool> get canAddGroup async {
    final result = await customSelect(
      'SELECT COUNT(*) as count FROM book_groups WHERE group_id >= 0 OR group_id = ? LIMIT 64',
      variables: [Variable.withInt(-9223372036854775808)], // Long.MIN_VALUE
      readsFrom: {bookGroups},
    ).getSingleOrNull();

    final count = result?.data['count'] as int? ?? 0;
    return count < 64;
  }

  /// 启用分组（对应原项目 enableGroup）
  Future<void> enableGroup(int groupId) async {
    // 对应原项目 BookGroupDao.kt Line 73-74
    // update book_groups set show = 1 where groupId = :groupId
    await (update(bookGroups)..where((t) => t.groupId.equals(groupId))).write(
      const BookGroupsCompanion(show: Value(1)),
    );
  }

  /// 获取分组名称列表（对应原项目 getGroupNames）
  /// 注意：Drift 将驼峰命名转换为下划线命名
  Future<List<String>> getGroupNames(int id) async {
    // 对应原项目 BookGroupDao.kt Line 76-77
    // select groupName from book_groups where groupId > 0 and (groupId & :id) > 0
    final rows = await customSelect(
      'SELECT group_name FROM book_groups WHERE group_id > 0 AND (group_id & ?) > 0',
      variables: [Variable.withInt(id)],
      readsFrom: {bookGroups},
    ).map((row) => row.read<String>('group_name')).get();

    return rows;
  }

  // ==================== 插入/更新/删除方法 ====================

  /// 插入分组（对应原项目 insert）
  ///
  /// 支持单个插入和批量插入：
  /// - 单个插入：insertBookGroup(bookGroup: group1)
  /// - 批量插入：insertBookGroup(bookGroupList: [group1, group2])
  /// - 同时传入：insertBookGroup(bookGroup: g1, bookGroupList: [g2, g3]) - 都执行
  Future<void> insertBookGroup({
    bg.BookGroup? bookGroup,
    List<bg.BookGroup>? bookGroupList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Insert + vararg）
    await transaction(() async {
      if (bookGroup != null) {
        await into(bookGroups).insert(
          _bookGroupToCompanion(bookGroup),
          mode: InsertMode.insertOrReplace,
        );
      }

      if (bookGroupList != null && bookGroupList.isNotEmpty) {
        await batch((b) {
          b.insertAllOnConflictUpdate(
            bookGroups,
            bookGroupList.map((group) => _bookGroupToCompanion(group)).toList(),
          );
        });
      }
    });
  }

  /// 更新分组（对应原项目 update）
  ///
  /// 支持单个更新和批量更新：
  /// - 单个更新：updateBookGroup(bookGroup: group1)
  /// - 批量更新：updateBookGroup(bookGroupList: [group1, group2])
  /// - 同时传入：updateBookGroup(bookGroup: g1, bookGroupList: [g2, g3]) - 都执行
  Future<void> updateBookGroup({
    bg.BookGroup? bookGroup,
    List<bg.BookGroup>? bookGroupList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Update + vararg）
    await transaction(() async {
      if (bookGroup != null) {
        await (update(bookGroups)
              ..where((tbl) => tbl.groupId.equals(bookGroup.groupId)))
            .write(_bookGroupToCompanion(bookGroup));
      }

      if (bookGroupList != null && bookGroupList.isNotEmpty) {
        await batch((b) {
          for (final group in bookGroupList) {
            b.update(
              bookGroups,
              _bookGroupToCompanion(group),
              where: (tbl) => tbl.groupId.equals(group.groupId),
            );
          }
        });
      }
    });
  }

  /// 删除分组（对应原项目 delete）
  ///
  /// 支持单个删除和批量删除：
  /// - 单个删除：deleteBookGroup(bookGroup: group1)
  /// - 批量删除：deleteBookGroup(bookGroupList: [group1, group2])
  /// - 同时传入：deleteBookGroup(bookGroup: g1, bookGroupList: [g2, g3]) - 都执行
  Future<void> deleteBookGroup({
    bg.BookGroup? bookGroup,
    List<bg.BookGroup>? bookGroupList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Delete + vararg）
    await transaction(() async {
      if (bookGroup != null) {
        await (delete(
          bookGroups,
        )..where((tbl) => tbl.groupId.equals(bookGroup.groupId))).go();
      }

      if (bookGroupList != null && bookGroupList.isNotEmpty) {
        await batch((b) {
          for (final group in bookGroupList) {
            b.delete(bookGroups, _bookGroupToCompanion(group));
          }
        });
      }
    });
  }

  // ==================== 工具方法 ====================

  /// 检查 ID 是否在规则范围内（对应原项目 isInRules）
  bool isInRules(int id) {
    // 对应原项目 BookGroupDao.kt Line 88-93
    if (id < 0) {
      return true;
    }
    return id & (id - 1) == 0;
  }

  /// 获取未使用的 ID（对应原项目 getUnusedId）
  Future<int> getUnusedId() async {
    int id = 1;
    final sum = await idsSum;

    while ((id & sum) != 0) {
      id = id << 1; // 左移一位
    }

    return id;
  }

  // ==================== 数据映射方法 ====================

  /// 将 Drift 行数据映射到 BookGroup 实体
  /// 支持 Drift 类型安全查询（select）和 customSelect 两种方式
  bg.BookGroup _mapToBookGroup(dynamic row) {
    // customSelect 返回 QueryRow，需要用 row.read<T>('column_name') 方式访问
    if (row is QueryRow) {
      return bg.BookGroup(
        groupId: row.read<int>('group_id'),
        groupName: row.read<String>('group_name'),
        cover: row.read<String?>('cover'),
        order: row.read<int>('order'),
        enableRefresh: row.read<int>('enable_refresh') == 1,
        show: row.read<int>('show') == 1,
        bookSort: row.read<int>('book_sort'),
        // 对应上游 only_update_read（D-P1-1 加列时漏了映射）
        onlyUpdateRead: row.read<int>('only_update_read') == 1,
      );
    }
    // Drift 类型安全查询返回 BookGroupsData，使用属性访问
    return bg.BookGroup(
      groupId: row.groupId as int,
      groupName: row.groupName as String,
      cover: row.cover as String?,
      order: row.order as int,
      enableRefresh: (row.enableRefresh as int) == 1,
      show: (row.show as int) == 1,
      bookSort: row.bookSort as int,
      onlyUpdateRead: (row.onlyUpdateRead as int) == 1,
    );
  }

  /// 将 BookGroup 实体转换为 Drift Companion
  BookGroupsCompanion _bookGroupToCompanion(bg.BookGroup bookGroup) {
    return BookGroupsCompanion(
      groupId: Value(bookGroup.groupId),
      groupName: Value(bookGroup.groupName),
      cover: Value(bookGroup.cover),
      order: Value(bookGroup.order),
      enableRefresh: Value(bookGroup.enableRefresh ? 1 : 0),
      show: Value(bookGroup.show ? 1 : 0),
      bookSort: Value(bookGroup.bookSort),
      onlyUpdateRead: Value(bookGroup.onlyUpdateRead ? 1 : 0),
    );
  }
}
