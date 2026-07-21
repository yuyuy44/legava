/// 导入旧数据
///
/// 对应原项目: io.legado.app.help.storage.ImportOldData
///
/// 负责从旧版本 Legado 导入数据，进行格式转换和迁移
library;

import 'dart:convert';
import 'dart:io';

import 'package:legava_flutter/constants/app_const.dart';
import 'package:legava_flutter/data/app_database.dart';

import '../../constants/book_type.dart';
import '../../data/entities/book.dart';
import '../../data/entities/book_source.dart';
import '../../data/entities/rule/toc_rule.dart';
import '../replace_analyzer.dart';
import '../../utils/json_extensions.dart'; // JsonExtensions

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
    final dir = Directory(oldDataPath);
    if (!await dir.exists()) {
      throw FileSystemException('旧数据目录不存在', oldDataPath);
    }

    // Step 1: 导入书架
    try {
      final shelfFile = File('$oldDataPath/myBookShelf.json');
      if (await shelfFile.exists()) {
        final json = await shelfFile.readAsString();
        await importOldBookshelf(json);
      }
    } catch (e) {
      // 原项目无对应日志，忽略
    }
    onProgress?.call(0.33);

    // Step 2: 导入书源
    try {
      final sourceFile = File('$oldDataPath/myBookSource.json');
      if (await sourceFile.exists()) {
        final json = await sourceFile.readAsString();
        await importOldSource(json);
      }
    } catch (e) {
      // 原项目无对应日志，忽略
    }
    onProgress?.call(0.66);

    // Step 3: 导入替换规则
    try {
      final ruleFile = File('$oldDataPath/myBookReplaceRule.json');
      if (await ruleFile.exists()) {
        final json = await ruleFile.readAsString();
        await importOldReplaceRule(json);
      }
    } catch (e) {
      // 原项目无对应日志，忽略
    }
    onProgress?.call(1.0);
  }

  /// 导入旧版本书架
  ///
  /// 对应原项目: private fun importOldBookshelf(json: String): Int
  static Future<int> importOldBookshelf(String json) async {
    try {
      final books = await _fromOldBooks(json);
      if (books.isEmpty) return 0;

      await appDb.bookDao.insertBook(booksList: books);
      return books.length;
    } catch (e) {
      return 0;
    }
  }

  /// 导入旧版本书源
  ///
  /// 对应原项目: fun importOldSource(json: String): Int
  static Future<int> importOldSource(String json) async {
    try {
      final sources = await _fromOldBookSources(json);
      if (sources.isEmpty) return 0;

      await appDb.bookSourceDao.insertBookSource(bookSourcesList: sources);
      return sources.length;
    } catch (e) {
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
        return 0;
      }

      final rules = result.value;
      if (rules == null || rules.isEmpty) return 0;

      // 批量插入（单事务，避免逐条 await 的 N 次事务开销）
      await appDb.replaceRuleDao.insertReplaceRule(replaceRulesList: rules);
      return rules.length;
    } catch (e) {
      return 0;
    }
  }

  /// 从旧格式解析书籍列表
  ///
  /// 对应原项目: private fun fromOldBooks(json: String): List< Book >
  ///
  /// 解析旧格式 JSON 并返回书籍列表，跳过已存在的书籍（去重）
  static Future<List<Book>> _fromOldBooks(String json) async {
    final books = <Book>[];

    try {
      // 旧版数据可能较大，使用 isolate 解码避免阻塞 UI
      final items = await JsonExtensions.decodeInIsolate(json) as List;
      // 获取已存在的书籍 URL 集合，用于去重（对应原项目 existingBooks）
      final existingBooks = (await appDb.bookDao.allBookUrls).toSet();

      for (final item in items) {
        final jsonItem = item as Map<String, dynamic>;
        final book = Book();

        // 解析书籍 URL
        book.bookUrl = jsonItem['noteUrl'] as String? ?? '';
        if (book.bookUrl.isEmpty) continue;

        // 去重：跳过已存在的书籍（对应原项目 if (book.bookUrl in existingBooks) continue）
        if (existingBooks.contains(book.bookUrl)) {
          continue;
        }

        // 解析书籍信息（对应原项目 jsonPath: 缺失字段返回 null，仍继续填充其他字段）
        final bookInfo = jsonItem['bookInfoBean'] as Map<String, dynamic>?;

        // 基础字段（不依赖 bookInfoBean）
        book.name = bookInfo?['name'] as String? ?? '';
        book.origin = jsonItem['tag'] as String? ?? '';
        book.originName = bookInfo?['origin'] as String? ?? '';
        book.author = bookInfo?['author'] as String? ?? '';

        // 判断书籍类型
        final local = book.origin == 'loc_book' ? BookType.local : 0;
        final isAudio = bookInfo?['bookSourceType'] == 'AUDIO';
        book.type = local | (isAudio ? BookType.audio : BookType.text);

        // 解析其他字段
        book.tocUrl = bookInfo?['chapterUrl'] as String? ?? book.bookUrl;
        book.coverUrl = bookInfo?['coverUrl'] as String?;
        book.customCoverUrl = jsonItem['customCoverPath'] as String?;
        book.lastCheckTime = bookInfo?['finalRefreshData'] as int? ?? 0;
        // 对应原项目 Restore.kt Line 146: book.canUpdate = jsonItem.readBool("$.allowUpdate") == true
        // 即 null 时为 false（与原项目行为一致）
        book.canUpdate = jsonItem['allowUpdate'] as bool? ?? false;
        book.totalChapterNum = jsonItem['chapterListSize'] as int? ?? 0;
        book.durChapterIndex = jsonItem['durChapter'] as int? ?? 0;
        book.durChapterTitle = jsonItem['durChapterName'] as String?;
        book.durChapterPos = jsonItem['durChapterPage'] as int? ?? 0;
        // 对应原项目: book.durChapterTime = jsonItem.readLong("$.finalDate") ?: 0
        book.durChapterTime = jsonItem['finalDate'] as int? ?? 0;

        // 补全缺失字段（对应原项目 fromOldBooks）
        book.intro = bookInfo?['introduce'] as String?;
        book.latestChapterTitle = jsonItem['lastChapterName'] as String?;
        book.lastCheckCount = jsonItem['newChapters'] as int? ?? 0;
        book.order = jsonItem['serialNumber'] as int? ?? 0;
        book.variable = jsonItem['variable'] as String?;
        book.setUseReplaceRule(jsonItem['useReplaceRule'] as bool? ?? false);

        books.add(book);
      }
    } catch (e) {
      // 原项目无对应日志，忽略
    }

    return books;
  }

  /// 从旧格式解析书源列表
  ///
  /// 对应原项目: private fun fromOldBookSources(json: String): List< BookSource >
  ///
  /// 对应原项目 ImportOldData.kt Line 163-172: 遍历 items 时调用 fromOldBookSource
  /// 进行旧格式到新格式的转换（**关键**: 不能直接用 BookSource.fromJson）。
  static Future<List<BookSource>> _fromOldBookSources(String json) async {
    final sources = <BookSource>[];

    try {
      // 旧版数据可能较大，使用 isolate 解码避免阻塞 UI
      final items = await JsonExtensions.decodeInIsolate(json) as List;

      for (final item in items) {
        final jsonItem = item as Map<String, dynamic>;

        // 调用 fromOldBookSource 进行旧格式转换（对应原项目 Line 168）
        try {
          final source = fromOldBookSource(jsonItem);
          sources.add(source);
        } catch (e) {
          // 对应原项目无对应日志，忽略格式错误的书源
        }
      }
    } catch (e) {
      // 原项目无对应日志，忽略
    }

    return sources;
  }

  /// 从旧格式 JSON 对象解析单个书源
  ///
  /// 对应原项目: fun fromOldBookSource(jsonItem: DocumentContext): BookSource (Line 174-243)
  ///
  /// [jsonItem] 旧格式书源的 JSON 对象
  static BookSource fromOldBookSource(Map<String, dynamic> jsonItem) {
    final source = BookSource();

    // 基础字段
    source.bookSourceUrl =
        jsonItem['bookSourceUrl'] as String? ?? '';
    if (source.bookSourceUrl.isEmpty) {
      throw Exception('格式不对: 缺少 bookSourceUrl');
    }
    source.bookSourceName = jsonItem['bookSourceName'] as String? ?? '';
    source.bookSourceGroup = jsonItem['bookSourceGroup'] as String?;
    source.loginUrl = jsonItem['loginUrl'] as String?;
    source.loginUi = jsonItem['loginUi'] as String?;
    source.loginCheckJs = jsonItem['loginCheckJs'] as String?;
    source.coverDecodeJs = jsonItem['coverDecodeJs'] as String?;
    source.bookSourceComment = jsonItem['bookSourceComment'] as String? ?? '';
    source.bookUrlPattern = jsonItem['ruleBookUrlPattern'] as String?;
    source.customOrder = jsonItem['serialNumber'] as int? ?? 0;
    source.header = _uaToHeader(jsonItem['httpUserAgent'] as String?);
    source.searchUrl = _toNewUrl(jsonItem['ruleSearchUrl'] as String?);
    source.exploreUrl = _toNewUrls(jsonItem['ruleFindUrl'] as String?);

    // 书源类型
    final bookSourceTypeStr = jsonItem['bookSourceType'] as String?;
    source.bookSourceType =
        bookSourceTypeStr == 'AUDIO' ? 1 : 0; // 1=audio, 0=default

    source.enabled = jsonItem['enable'] as bool? ?? true;
    if (source.exploreUrl == null || source.exploreUrl!.trim().isEmpty) {
      source.enabledExplore = false;
    }

    // 搜索规则（对应原项目 Line 197-206）
    source.ruleSearch = SearchRule(
      bookList: _toNewRule(jsonItem['ruleSearchList'] as String?),
      name: _toNewRule(jsonItem['ruleSearchName'] as String?),
      author: _toNewRule(jsonItem['ruleSearchAuthor'] as String?),
      intro: _toNewRule(jsonItem['ruleSearchIntroduce'] as String?),
      kind: _toNewRule(jsonItem['ruleSearchKind'] as String?),
      bookUrl: _toNewRule(jsonItem['ruleSearchNoteUrl'] as String?),
      coverUrl: _toNewRule(jsonItem['ruleSearchCoverUrl'] as String?),
      lastChapter: _toNewRule(jsonItem['ruleSearchLastChapter'] as String?),
    );

    // 发现规则（对应原项目 Line 207-216）
    source.ruleExplore = ExploreRule(
      bookList: _toNewRule(jsonItem['ruleFindList'] as String?),
      name: _toNewRule(jsonItem['ruleFindName'] as String?),
      author: _toNewRule(jsonItem['ruleFindAuthor'] as String?),
      intro: _toNewRule(jsonItem['ruleFindIntroduce'] as String?),
      kind: _toNewRule(jsonItem['ruleFindKind'] as String?),
      bookUrl: _toNewRule(jsonItem['ruleFindNoteUrl'] as String?),
      coverUrl: _toNewRule(jsonItem['ruleFindCoverUrl'] as String?),
      lastChapter: _toNewRule(jsonItem['ruleFindLastChapter'] as String?),
    );

    // 详情规则（对应原项目 Line 217-226）
    source.ruleBookInfo = BookInfoRule(
      init: _toNewRule(jsonItem['ruleBookInfoInit'] as String?),
      name: _toNewRule(jsonItem['ruleBookName'] as String?),
      author: _toNewRule(jsonItem['ruleBookAuthor'] as String?),
      intro: _toNewRule(jsonItem['ruleIntroduce'] as String?),
      kind: _toNewRule(jsonItem['ruleBookKind'] as String?),
      coverUrl: _toNewRule(jsonItem['ruleCoverUrl'] as String?),
      lastChapter: _toNewRule(jsonItem['ruleBookLastChapter'] as String?),
      tocUrl: _toNewRule(jsonItem['ruleChapterUrl'] as String?),
    );

    // 目录规则（对应原项目 Line 227-232）
    source.ruleToc = TocRule(
      chapterList: _toNewRule(jsonItem['ruleChapterList'] as String?),
      chapterName: _toNewRule(jsonItem['ruleChapterName'] as String?),
      chapterUrl: _toNewRule(jsonItem['ruleContentUrl'] as String?),
      nextTocUrl: _toNewRule(jsonItem['ruleChapterUrlNext'] as String?),
    );

    // 正文规则（对应原项目 Line 233-241）
    var content = _toNewRule(jsonItem['ruleBookContent'] as String?) ?? '';
    if (content.startsWith('\$') && !content.startsWith('\$.')) {
      content = content.substring(1);
    }
    source.ruleContent = ContentRule(
      content: content,
      replaceRegex:
          _toNewRule(jsonItem['ruleBookContentReplace'] as String?),
      nextContentUrl: _toNewRule(jsonItem['ruleContentUrlNext'] as String?),
    );

    return source;
  }

  // ==================== 旧格式规则转换辅助方法 ====================
  // 对应原项目: ImportOldData.kt Line 246-371

  /// 旧规则适配（对应原项目 toNewRule Line 250-301）
  ///
  /// 转换规则：
  /// - #正则#替换内容 替换成 ##正则##替换内容
  /// - | 替换成 ||
  /// - & 替换成 &&
  static String? _toNewRule(String? oldRule) {
    if (oldRule == null || oldRule.trim().isEmpty) return null;
    var newRule = oldRule;
    var reverse = false;
    var allinone = false;

    if (oldRule.startsWith('-')) {
      reverse = true;
      newRule = oldRule.substring(1);
    }
    if (newRule.startsWith('+')) {
      allinone = true;
      newRule = newRule.substring(1);
    }

    if (!_isSpecialRule(newRule)) {
      if (newRule.contains('#') && !newRule.contains('##')) {
        // 对应原项目 ImportOldData.kt Line 271-272:
        //   newRule = oldRule.replace("#", "##")
        // 注意: 原项目此处使用 oldRule（包含 +/- 前缀）做替换，疑似 bug；
        // 此处按"一致性 > 可用性"原则对齐原项目行为。
        newRule = oldRule.replaceAll('#', '##');
      }
      if (newRule.contains('|') && !newRule.contains('||')) {
        if (newRule.contains('##')) {
          final list = newRule.split('##');
          if (list[0].contains('|')) {
            newRule = list[0].replaceAll('|', '||');
            for (var i = 1; i < list.length; i++) {
              newRule += '##${list[i]}';
            }
          }
        } else {
          newRule = newRule.replaceAll('|', '||');
        }
      }
      if (newRule.contains('&') &&
          !newRule.contains('&&') &&
          !newRule.contains('http') &&
          !newRule.startsWith('/')) {
        newRule = newRule.replaceAll('&', '&&');
      }
    }

    if (allinone) {
      newRule = '+$newRule';
    }
    if (reverse) {
      newRule = '-$newRule';
    }
    return newRule;
  }

  /// 判断是否为特殊规则（不需要转换 # | & 的规则）
  static bool _isSpecialRule(String rule) {
    return rule.toLowerCase().startsWith('@css:') ||
        rule.toLowerCase().startsWith('@xpath:') ||
        rule.startsWith('//') ||
        rule.startsWith('##') ||
        rule.startsWith(':') ||
        rule.toLowerCase().contains('@js:') ||
        rule.toLowerCase().contains('<js>');
  }

  /// 旧 URL 格式转换（多 URL，对应原项目 toNewUrls Line 304-316）
  static String? _toNewUrls(String? oldUrls) {
    if (oldUrls == null || oldUrls.trim().isEmpty) return null;
    if (oldUrls.startsWith('@js:') || oldUrls.startsWith('<js>')) {
      return oldUrls;
    }
    if (!oldUrls.contains('\n') && !oldUrls.contains('&&')) {
      return _toNewUrl(oldUrls);
    }
    final urls = oldUrls.split(RegExp(r'(&&|\r?\n)+'));
    return urls
        .map((it) => _toNewUrl(it)?.replaceAll(RegExp(r'\n\s*'), '') ?? '')
        .where((it) => it.isNotEmpty)
        .join('\n');
  }

  /// 旧 URL 格式转换（单个 URL，对应原项目 toNewUrl Line 318-365）
  static String? _toNewUrl(String? oldUrl) {
    if (oldUrl == null || oldUrl.trim().isEmpty) return null;
    var url = oldUrl;

    if (oldUrl.toLowerCase().startsWith('<js>')) {
      url = url.replaceAll('=searchKey', '={{key}}')
          .replaceAll('=searchPage', '={{page}}');
      return url;
    }

    final map = <String, String>{};

    // 处理 header（对应原项目 headerPattern，Pattern.CASE_INSENSITIVE）
    final headerMatch = RegExp(
      r'@Header:\{.*?\}',
      caseSensitive: false,
    ).firstMatch(url);
    if (headerMatch != null) {
      final header = headerMatch.group(0)!;
      url = url.replaceAll(header, '');
      map['headers'] = header.substring(8); // 去掉 @Header:
    }

    var urlList = url.split('|');
    url = urlList[0];
    if (urlList.length > 1) {
      final charsetPart = urlList[1];
      final charsetMatch = RegExp(r'charset=([^&]+)').firstMatch(charsetPart);
      if (charsetMatch != null) {
        map['charset'] = charsetMatch.group(1)!;
      }
    }

    // 处理 JS 嵌入（对应原项目 jsPattern）
    // 对应原项目: Pattern.compile("\\{\\{.+?\\}\\}", Pattern.CASE_INSENSITIVE)
    final jsPattern = RegExp(r'\{\{.+?\}\}', caseSensitive: false);
    final jsList = <String>[];
    var jsMatch = jsPattern.firstMatch(url);
    while (jsMatch != null) {
      jsList.add(jsMatch.group(0)!);
      url = url.replaceFirst(jsMatch.group(0)!, '\$${jsList.length - 1}');
      jsMatch = jsPattern.firstMatch(url);
    }

    url = url.replaceAll('{', '<').replaceAll('}', '>');
    url = url.replaceAll('searchKey', '{{key}}');
    url = url.replaceAllMapped(
      RegExp(r'<searchPage([-+]1)>'),
      (m) => '{{page${m.group(1)}}}',
    );
    url = url.replaceAllMapped(
      RegExp(r'searchPage([-+]1)'),
      (m) => '{{page${m.group(1)}}}',
    );
    url = url.replaceAll('searchPage', '{{page}}');

    for (var i = 0; i < jsList.length; i++) {
      url = url.replaceAll(
        '\$$i',
        jsList[i]
            .replaceAll('searchKey', 'key')
            .replaceAll('searchPage', 'page'),
      );
    }

    urlList = url.split('@');
    url = urlList[0];
    if (urlList.length > 1) {
      map['method'] = 'POST';
      map['body'] = urlList[1];
    }

    if (map.isNotEmpty) {
      url += ',${jsonEncode(map)}';
    }

    return url;
  }

  /// UA 转 Header（对应原项目 uaToHeader Line 367-371）
  ///
  /// 使用 AppConst.uaName 常量，与原项目 AppConst.UA_NAME 对齐。
  static String? _uaToHeader(String? ua) {
    if (ua == null || ua.isEmpty) return null;
    final map = {AppConst.uaName: ua};
    return jsonEncode(map);
  }
}
