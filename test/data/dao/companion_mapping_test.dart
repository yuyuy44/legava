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
    'ReplaceRules': 'lib/data/dao/replace_rule_dao.dart',
    'SearchBooks': 'lib/data/dao/search_book_dao.dart',
    'SearchKeywords': 'lib/data/dao/search_keyword_dao.dart',
    'Cookies': 'lib/data/dao/cookie_dao.dart',
    'Bookmarks': 'lib/data/dao/bookmark_dao.dart',
    'RssReadRecords': 'lib/data/dao/rss_read_record_dao.dart',
    'RssStars': 'lib/data/dao/rss_star_dao.dart',
    'TxtTocRules': 'lib/data/dao/txt_toc_rule_dao.dart',
    'ReadRecords': 'lib/data/dao/read_record_dao.dart',
    'HttpTTS': 'lib/data/dao/http_tts_dao.dart',
    'AutoTaskRules': 'lib/data/dao/auto_task_dao.dart',
    'RuleSubs': 'lib/data/dao/rule_sub_dao.dart',
    'DictRules': 'lib/data/dao/dict_rule_dao.dart',
    'KeyboardAssists': 'lib/data/dao/keyboard_assists_dao.dart',
    'Servers': 'lib/data/dao/server_dao.dart',
    'HighlightRules': 'lib/data/dao/highlight_rule_dao.dart',
    'Highlights': 'lib/data/dao/highlight_dao.dart',
  };

  /// 从 schema 里取出某张表声明的列名
  ///
  /// **跳过 `autoIncrement()` 的列**：自增主键不该由 DAO 显式写入，
  /// 交给数据库生成才是对的。
  List<String> columnsOf(String schema, String table) {
    final block = RegExp(
      'class $table extends Table \\{(.*?)\\n\\}',
      dotAll: true,
    ).firstMatch(schema);
    if (block == null) return const [];
    final result = <String>[];
    final defs = RegExp(
      r'(?:Column|Column\?)\s+get\s+(\w+)\s*=>([^;]*);',
      dotAll: true,
    ).allMatches(block.group(1)!);
    for (final m in defs) {
      if (m.group(2)!.contains('autoIncrement()')) continue;
      result.add(m.group(1)!);
    }
    return result;
  }

  /// 取出所有 `XxxCompanion(...)` / `XxxCompanion.insert(...)` 的括号内文本
  List<String> companionBlocksOf(String source) {
    final result = <String>[];
    final pattern = RegExp(r'\w+Companion(?:\.insert)?\(');
    for (final m in pattern.allMatches(source)) {
      var depth = 1;
      var i = m.end;
      while (i < source.length && depth > 0) {
        if (source[i] == '(') {
          depth++;
        } else if (source[i] == ')') {
          depth--;
        }
        i++;
      }
      result.add(source.substring(m.end, i - 1));
    }
    return result;
  }

  /// 从 DAO 源码里取出 Companion 映射到的字段名
  ///
  /// 只统计 **Companion 构造块内**的 `字段:` —— 在整份源码里搜会把
  /// 「读取映射构造实体」时的字段也算进来，从而把真正缺失的写入掩盖掉。
  ///
  /// 两种写法都认：`字段: Value(...)` 与 `Companion.insert` 里的
  /// `字段: 值,`（如 `uuid: rule.uuid`）。
  Set<String> mappedFieldsOf(String daoSource) {
    final result = <String>{};
    for (final block in companionBlocksOf(daoSource)) {
      for (final m in RegExp(
        r'^\s*(\w+):',
        multiLine: true,
      ).allMatches(block)) {
        result.add(m.group(1)!);
      }
    }
    return result;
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

  /// 表 → 读取映射函数（返回**完整实体**的那些）
  ///
  /// `_mapToBookSourcePart` 这类只取部分列的摘要映射不在此列。
  const tableReaders = <String, List<String>>{
    'Books': ['_mapToBook', '_mapRowToBook'],
    'BookGroups': ['_mapToBookGroup'],
    'BookSources': ['_mapToBookSource'],
    'RssSources': ['_mapToRssSource'],
    'Chapters': ['_mapToBookChapter'],
    'RssArticles': ['_mapToRssArticle'],
    'ReplaceRules': ['_mapToReplaceRule'],
    'SearchBooks': ['_mapToSearchBook'],
    'SearchKeywords': ['_mapToSearchKeyword'],
    'Cookies': ['_mapToCookie'],
    'Bookmarks': ['_mapToBookmark'],
    'RssReadRecords': ['_mapToRssReadRecord'],
    'RssStars': ['_mapToRssStar', '_mapRowToRssStar'],
    'TxtTocRules': ['_mapToTxtTocRule'],
    'ReadRecords': ['_mapToReadRecord'],
    'HttpTTS': ['_mapToHttpTTS'],
    'AutoTaskRules': ['_mapToRule'],
    'RuleSubs': ['_mapToRuleSub'],
    'DictRules': ['_mapToDictRule'],
    'KeyboardAssists': ['_mapToKeyboardAssist'],
    'Servers': ['_mapToServer'],
    'HighlightRules': ['_mapRow'],
    'Highlights': ['_mapRow'],
  };

  /// 取函数体：支持块体 `{...}`（按花括号计数，兼容嵌套）和箭头体 `=> ...;`
  String? bodyOf(String source, String funcName) {
    final name = RegExp.escape(funcName);
    // 块体
    final block = RegExp(
      '\\n  [\\w.<>?]+\\s+$name\\([^)]*\\)\\s*(?:async\\s*)?\\{',
      multiLine: true,
    ).firstMatch(source);
    if (block != null) {
      var depth = 1;
      var i = block.end;
      while (i < source.length && depth > 0) {
        if (source[i] == '{') {
          depth++;
        } else if (source[i] == '}') {
          depth--;
        }
        i++;
      }
      return source.substring(block.end, i - 1);
    }
    // 箭头体：`=> ...` 到行首两个空格的 `);`（多行）或 `;`
    final arrow = RegExp(
      '\\n  [\\w.<>?]+\\s+$name\\([^)]*\\)\\s*=>',
      multiLine: true,
    ).firstMatch(source);
    if (arrow != null) {
      final rest = source.substring(arrow.end);
      final end = RegExp(r'\n  \);').firstMatch(rest) ??
          RegExp(r';').firstMatch(rest);
      return end == null ? rest : rest.substring(0, end.end);
    }
    return null;
  }

  /// camelCase → snake_case（`bookUrl` → `book_url`）
  String snakeOf(String camel) => camel.replaceAllMapped(
    RegExp('[A-Z]'),
    (m) => '_${m[0]!.toLowerCase()}',
  );

  test('读取映射覆盖每一列', () {
    final schema = File('lib/data/app_database_schema.dart').readAsStringSync();
    final problems = <String>[];

    tableReaders.forEach((table, funcs) {
      final columns = columnsOf(schema, table);
      final daoPath = tableToDao[table]!;
      final source = File(daoPath).readAsStringSync();

      for (final func in funcs) {
        final body = bodyOf(source, func);
        if (body == null) {
          problems.add('$table: 找不到读取函数 $func（改名了？）');
          continue;
        }
        // 去掉注释行，避免「注释里提过」被当成已映射
        final code = body
            .split('\n')
            .where((l) => !l.trimLeft().startsWith('//'))
            .join('\n');

        final missing = <String>[];
        for (final col in columns) {
          final byField = RegExp(r'\b' + RegExp.escape(col) + r'\b').hasMatch(code);
          final byColumn = code.contains("'${snakeOf(col)}'");
          if (!byField && !byColumn) missing.add(col);
        }
        if (missing.isNotEmpty) {
          problems.add('$table.$func: 以下列没被读取 → ${missing.join(", ")}');
        }
      }
    });

    expect(
      problems,
      isEmpty,
      reason: '有列漏了读取映射，这些字段会「读出来永远是默认值」：\n${problems.join("\n")}',
    );
  });
}
