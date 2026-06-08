/// 导入旧数据
///
/// 对应原项目: io.legado.app.help.storage.ImportOldData
///
/// 负责从旧版本 Legado 导入数据，进行格式转换和迁移
library;

import 'dart:convert';
import 'dart:io';

import 'package:legado_flutter/data/app_database.dart';

import '../../constants/book_type.dart';
import '../../data/entities/book.dart';
import '../../data/entities/book_source.dart';
import '../replace_analyzer.dart';

/// 导入旧数据类
class ImportOldData {
  /// 导入旧版本数据
  ///
  /// 对应原项目: fun importUri()
  ///
  /// [oldDataPath] 旧数据路径
  /// [onProgress] 进度回调（0.0 - 1.0）
  static Future<void> importOldVersion({
    required String oldDataPath,
    void Function(double progress)? onProgress,
  }) async {
    print('ImportOldData - 开始导入旧版本数据');
    print('  - oldDataPath: $oldDataPath');

    final dir = Directory(oldDataPath);
    if (!await dir.exists()) {
      throw FileSystemException('旧数据目录不存在', oldDataPath);
    }

    // Step 1: 导入书架
    try {
      final shelfFile = File('$oldDataPath/myBookShelf.json');
      if (await shelfFile.exists()) {
        final json = await shelfFile.readAsString();
        final count = await importOldBookshelf(json);
        print('成功导入书架: $count 本');
      }
    } catch (e) {
      print('导入书架失败: $e');
    }
    onProgress?.call(0.33);

    // Step 2: 导入书源
    try {
      final sourceFile = File('$oldDataPath/myBookSource.json');
      if (await sourceFile.exists()) {
        final json = await sourceFile.readAsString();
        final count = await importOldSource(json);
        print('成功导入书源: $count 个');
      }
    } catch (e) {
      print('导入书源失败: $e');
    }
    onProgress?.call(0.66);

    // Step 3: 导入替换规则
    try {
      final ruleFile = File('$oldDataPath/myBookReplaceRule.json');
      if (await ruleFile.exists()) {
        final json = await ruleFile.readAsString();
        final count = await importOldReplaceRule(json);
        print('成功导入替换规则: $count 个');
      }
    } catch (e) {
      print('导入替换规则失败: $e');
    }
    onProgress?.call(1.0);

    print('ImportOldData - 旧数据导入完成');
  }

  /// 导入旧版本书架
  ///
  /// 对应原项目: private fun importOldBookshelf(json: String): Int
  static Future<int> importOldBookshelf(String json) async {
    try {
      final books = _fromOldBooks(json);
      if (books.isEmpty) return 0;

      await appDb.bookDao.insertBook(booksList: books);
      return books.length;
    } catch (e) {
      print('ImportOldData.importOldBookshelf - 失败: $e');
      return 0;
    }
  }

  /// 导入旧版本书源
  ///
  /// 对应原项目: fun importOldSource(json: String): Int
  static Future<int> importOldSource(String json) async {
    try {
      final sources = _fromOldBookSources(json);
      if (sources.isEmpty) return 0;

      await appDb.bookSourceDao.insertBookSource(bookSourcesList: sources);
      return sources.length;
    } catch (e) {
      print('ImportOldData.importOldSource - 失败: $e');
      return 0;
    }
  }

  /// 导入旧版本替换规则
  ///
  /// 对应原项目: private fun importOldReplaceRule(json: String): Int
  static Future<int> importOldReplaceRule(String json) async {
    try {
      final result = ReplaceAnalyzer.jsonToReplaceRules(json);

      if (!result.isSuccess) {
        print('ImportOldData.importOldReplaceRule - 解析失败: ${result.error}');
        return 0;
      }

      final rules = result.value;
      if (rules == null || rules.isEmpty) return 0;

      // ReplaceRuleDao 没有批量插入方法，逐个插入
      for (final rule in rules) {
        await appDb.replaceRuleDao.insertReplaceRule(replaceRule: rule);
      }
      return rules.length;
    } catch (e) {
      print('ImportOldData.importOldReplaceRule - 失败: $e');
      return 0;
    }
  }

  /// 从旧格式解析书籍列表
  ///
  /// 对应原项目: private fun fromOldBooks(json: String): List< Book >
  static List<Book> _fromOldBooks(String json) {
    final books = <Book>[];

    try {
      final items = jsonDecode(json) as List;

      for (final item in items) {
        final jsonItem = item as Map<String, dynamic>;
        final book = Book();

        // 解析书籍 URL
        book.bookUrl = jsonItem['noteUrl'] as String? ?? '';
        if (book.bookUrl.isEmpty) continue;

        // 解析书籍信息
        final bookInfo = jsonItem['bookInfoBean'] as Map<String, dynamic>?;
        if (bookInfo == null) continue;

        book.name = bookInfo['name'] as String? ?? '';
        book.origin = jsonItem['tag'] as String? ?? '';
        book.originName = bookInfo['origin'] as String? ?? '';
        book.author = bookInfo['author'] as String? ?? '';

        // 判断书籍类型
        final local = book.origin == 'loc_book' ? BookType.local : 0;
        final isAudio = bookInfo['bookSourceType'] == 'AUDIO';
        book.type = local | (isAudio ? BookType.audio : BookType.text);

        // 解析其他字段
        book.tocUrl = bookInfo['chapterUrl'] as String? ?? book.bookUrl;
        book.coverUrl = bookInfo['coverUrl'] as String?;
        book.customCoverUrl = jsonItem['customCoverPath'] as String?;
        book.lastCheckTime = bookInfo['finalRefreshData'] as int? ?? 0;
        book.canUpdate = jsonItem['allowUpdate'] as bool? ?? true;
        book.totalChapterNum = jsonItem['chapterListSize'] as int? ?? 0;
        book.durChapterIndex = jsonItem['durChapter'] as int? ?? 0;
        book.durChapterTitle = jsonItem['durChapterName'] as String?;
        book.durChapterPos = jsonItem['durChapterPage'] as int? ?? 0;
        book.durChapterTime = jsonItem['durChapterTime'] as int? ?? 0;

        books.add(book);
      }
    } catch (e) {
      print('ImportOldData._fromOldBooks - 解析失败: $e');
    }

    return books;
  }

  /// 从旧格式解析书源列表
  ///
  /// 对应原项目: private fun fromOldBookSources(json: String): List< BookSource >
  static List<BookSource> _fromOldBookSources(String json) {
    final sources = <BookSource>[];

    try {
      final items = jsonDecode(json) as List;

      for (final item in items) {
        final jsonItem = item as Map<String, dynamic>;

        // 尝试解析为 BookSource
        try {
          final source = BookSource.fromJson(jsonItem);
          sources.add(source);
        } catch (e) {
          print('ImportOldData._fromOldBookSources - 解析单个书源失败: $e');
        }
      }
    } catch (e) {
      print('ImportOldData._fromOldBookSources - 解析失败: $e');
    }

    return sources;
  }
}
