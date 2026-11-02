import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 表列 ↔ DAO 手写 Companion 映射的一致性检查
///
/// 背景：legava 的实体是手写类（不是 drift 生成的 row），每一列都要在
/// DAO 里手写 `xxx: Value(...)` 和 `xxx: row.read(...)`。历史上「加列但
/// 忘补映射」发生过 6 次（D-P1-1 的 persistedCoverUrl / 分卷进度 /
/// imgUrl / durPos / preload 三兄弟 / onlyUpdateRead），表现为
/// **写入成功但读出来永远是默认值**，很难从界面上察觉。
///
/// 这里用源码静态比对兜住：schema 里声明的列，必须在对应 DAO 的
/// Companion 映射里出现，否则直接失败。
void main() {
  /// 表名 → DAO 文件（相对仓库根，`flutter test` 的工作目录即仓库根）
  const tableToDao = {
    'Books': 'lib/data/dao/book_dao.dart',
    'BookGroups': 'lib/data/dao/book_group_dao.dart',
    'BookSources': 'lib/data/dao/book_source_dao.dart',
    'RssSources': 'lib/data/dao/rss_source_dao.dart',
    'Chapters': 'lib/data/dao/book_chapter_dao.dart',
    'RssArticles': 'lib/data/dao/rss_article_dao.dart',
  };

  /// 从 schema 里取出某张表声明的列名
  List<String> columnsOf(String schema, String table) {
    final block = RegExp(
      'class $table extends Table \\{(.*?)\\n\\}',
      dotAll: true,
    ).firstMatch(schema);
    if (block == null) return const [];
    return RegExp(r'(?:Column|Column\?)\s+get\s+(\w+)')
        .allMatches(block.group(1)!)
        .map((m) => m.group(1)!)
        .toList();
  }

  /// 从 DAO 源码里取出所有 `xxx: Value(` 的字段名
  Set<String> mappedFieldsOf(String daoSource) {
    // 只匹配代码行（行首缩进后紧跟 `字段: Value(`），避免注释干扰
    return RegExp(r'^\s+(\w+):\s*Value\(', multiLine: true)
        .allMatches(daoSource)
        .map((m) => m.group(1)!)
        .toSet();
  }

  test('schema 的每一列都在对应 DAO 的 Companion 映射里', () {
    final schema = File('lib/data/app_database_schema.dart').readAsStringSync();
    final problems = <String>[];

    tableToDao.forEach((table, daoPath) {
      final columns = columnsOf(schema, table);
      if (columns.isEmpty) {
        problems.add('$table: schema 里没解析到任何列（表名或结构变了？）');
        return;
      }
      final daoFile = File(daoPath);
      if (!daoFile.existsSync()) {
        problems.add('$table: 找不到 DAO 文件 $daoPath');
        return;
      }
      final mapped = mappedFieldsOf(daoFile.readAsStringSync());
      final missing = columns.where((c) => !mapped.contains(c)).toList();
      if (missing.isNotEmpty) {
        problems.add('$table: 以下列没有写入映射 → ${missing.join(", ")}');
      }
    });

    expect(
      problems,
      isEmpty,
      reason:
          '有列漏了 Companion 映射，这些字段会「写不进库」：\n${problems.join("\n")}',
    );
  });
}
