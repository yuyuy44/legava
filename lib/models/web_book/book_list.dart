/// 书籍列表解析 - 对应原 Android 项目的 model/webBook/BookList.kt
///
/// 负责从书源规则解析书籍列表、发现页分类等
library;

import 'package:legava/generated/i18n_keys.dart';

import 'dart:convert'; // jsonDecode

import '../../data/entities/book.dart';
import '../../data/entities/book_source.dart';
import '../../data/entities/search_book.dart';
import '../analyze_rule/analyze_rule_tool.dart';
import '../analyze_rule/analyze_url.dart'; // AnalyzeUrl
import '../analyze_rule/source_rule.dart';
import '../../helpers/html_formatter.dart';
import '../../utils/network_utils.dart';
import '../../utils/string_utils.dart';
import '../../utils/java_regex.dart'; // JavaRegex（Java 内联标志兼容层）
import '../../utils/json_extensions.dart'; // JsonExtensions
import '../../helpers/book/book_help.dart'; // BookHelp
import 'book_info.dart'; // BookInfoParser
import '../debug.dart'; // Debug

// AppI18n

/// SearchBook扩展 - 实现RuleDataInterface
extension SearchBookRuleDataExtension on SearchBook {
  String getRule() => '';
  dynamic getSource() => this;
}

/// 书籍列表解析器
class BookListParser {
  /// 解析书籍列表（对应原项目 Line 35-151）
  static Future<List<SearchBook>> parseBookList({
    required BookSource source,
    required String html,
    required String ruleList,
    required String ruleName,
    required String ruleAuthor,
    required String ruleCoverUrl,
    required String ruleBookUrl,
    required String ruleIntro,
    required String ruleKind,
    required String ruleWordCount,
    required String ruleLastChapter,
    String? baseUrl,
    bool isSearch = true,
    bool isRedirect = false,
    String? variable,
    bool Function(String name, String author, String? kind)? filter,
    bool Function(int size)? shouldBreak, // 添加 shouldBreak 参数
    AnalyzeUrl? analyzeUrl, // 对应原项目 analyzeUrl 参数
  }) async {
    try {
      final books = <SearchBook>[];

      // 对齐原项目 BookList.kt Line 46-51:
      //   body ?: throw NoStackTraceException(
      //       appCtx.getString(R.string.error_get_web_content, analyzeUrl.ruleUrl)
      //   )
      // 在解析前显式检查 html 是否为空，避免后续 getElementsAsync 静默返回空列表
      // 导致误判为详情页解析（_parseAsDetailPage → BookInfoParser 抛 "HTML内容为空"）
      if (html.isEmpty) {
        // 对齐上游 appCtx.getString(R.string.error_get_web_content, url)
        throw Exception(I18nFmt.errorGetWebContent(baseUrl ?? ''));
      }

      // 对齐原项目 BookList.kt Line 53-54:
      //   Debug.log(bookSource.bookSourceUrl, "≡获取成功:${analyzeUrl.ruleUrl}")
      //   Debug.log(bookSource.bookSourceUrl, body, state = 10)
      // 输出 HTML 内容到 sourceDebug，便于调试解析失败问题
      Debug.log(sourceUrl: source.bookSourceUrl, msg: '≡获取成功:$baseUrl');
      Debug.log(sourceUrl: source.bookSourceUrl, msg: html, state: 10);

      // 创建 AnalyzeRule 实例（对应原项目 Line 55-58）
      final analyzeRule = AnalyzeRule(source: source);
      try {
        analyzeRule.setContent(html);
        if (baseUrl != null) {
          analyzeRule.setBaseUrl(baseUrl);
        }
        analyzeRule.setRedirectUrl(baseUrl ?? '');

        // 检查发现页 JSON 格式（对应原项目 Line 59-61）
        if (!isSearch) {
          _checkExploreJson(source);
        }

        // 检查是否为详情页（通过 bookUrlPattern 匹配）（对应原项目 Line 62-81）
        if (isSearch && source.bookUrlPattern != null && baseUrl != null) {
          // 原项目: baseUrl.matches(it.toRegex())——整串匹配，不是 hasMatch
          if (JavaRegex.matches(baseUrl, source.bookUrlPattern!)) {
            Debug.log(sourceUrl: source.bookSourceUrl, msg: '≡链接为详情页');
            // 按详情页解析
            final book = await _parseAsDetailPage(
              source,
              analyzeRule,
              html,
              baseUrl,
              variable,
              isRedirect,
              filter,
              analyzeUrl,
            );
            if (book != null) {
              book.infoHtml = html;
              books.add(book);
            }
            return books;
          }
        }

        // 解析列表规则（对应原项目 Line 82-96）
        var listRule = ruleList;
        var reverse = false;

        if (listRule.startsWith('-')) {
          reverse = true;
          listRule = listRule.substring(1);
        }
        if (listRule.startsWith('+')) {
          listRule = listRule.substring(1);
        }

        // 获取列表元素（对应原项目 Line 97-99）
        Debug.log(sourceUrl: source.bookSourceUrl, msg: '┌获取书籍列表');
        final collections = await analyzeRule.getElementsAsync(listRule);
        Debug.log(
          sourceUrl: source.bookSourceUrl,
          msg: '└列表大小:${collections.length}',
        );

        // 如果列表为空且没有 bookUrlPattern，尝试按详情页解析
        //
        // 对齐上游 BookList.kt:100 `bookUrlPattern.isNullOrEmpty()`：
        // 编辑页通常把空值存成 ""，只判 null 会让空模式的源多解析出一本假书。
        if (collections.isEmpty && (source.bookUrlPattern ?? '').isEmpty) {
          final book = await _parseAsDetailPage(
            source,
            analyzeRule,
            html,
            baseUrl ?? '',
            variable,
            isRedirect,
            filter,
            analyzeUrl,
          );
          if (book != null) {
            book.infoHtml = html;
            books.add(book);
          }
          return books;
        }

        // 分割规则
        final nameRules = analyzeRule.splitSourceRule(ruleName);
        final bookUrlRules = analyzeRule.splitSourceRule(ruleBookUrl);
        final authorRules = analyzeRule.splitSourceRule(ruleAuthor);
        final coverUrlRules = analyzeRule.splitSourceRule(ruleCoverUrl);
        final introRules = analyzeRule.splitSourceRule(ruleIntro);
        final kindRules = analyzeRule.splitSourceRule(ruleKind);
        final lastChapterRules = analyzeRule.splitSourceRule(ruleLastChapter);
        final wordCountRules = analyzeRule.splitSourceRule(ruleWordCount);

        // 遍历列表项（对应原项目 Line 119-141）
        for (int index = 0; index < collections.length; index++) {
          final item = collections[index];

          final book = await _parseSearchItem(
            source,
            analyzeRule,
            item,
            baseUrl ?? '',
            variable,
            index == 0, // log第一个
            filter,
            nameRules: nameRules,
            bookUrlRules: bookUrlRules,
            authorRules: authorRules,
            coverUrlRules: coverUrlRules,
            introRules: introRules,
            kindRules: kindRules,
            lastChapterRules: lastChapterRules,
            wordCountRules: wordCountRules,
          );

          if (book != null) {
            // 如果当前URL等于书籍 URL，保存 infoHtml（对应原项目 Line 133-135）
            if (baseUrl == book.bookUrl) {
              book.infoHtml = html;
            }
            books.add(book);
          }

          // 检查是否应该中断（对应原项目 Line 138-140）
          if (shouldBreak?.call(books.length) == true) {
            break;
          }
        }

        // 去重（对应原项目 Line 142-144）
        // 使用 LinkedHashSet 保持插入顺序并去重
        final seen = <String>{};
        var uniqueBooks = <SearchBook>[];
        for (final book in books) {
          if (!seen.contains(book.bookUrl)) {
            seen.add(book.bookUrl);
            uniqueBooks.add(book);
          }
        }

        // 反转（如果需要）（对应原项目 Line 145-147）
        if (reverse) {
          uniqueBooks = uniqueBooks.reversed.toList();
        }

        Debug.log(
          sourceUrl: source.bookSourceUrl,
          msg: '◇书籍总数:${uniqueBooks.length}',
        );
        return uniqueBooks;
      } finally {
        analyzeRule.dispose();
      }
    } catch (e) {
      // 对齐上游 BookList.kt：**不包装异常**，原样抛出。
      // 上游空响应/正文为空/规则错误都是带着自己的文案直接冒泡
      // （error_get_web_content、ContentEmptyException…），
      // 包成「解析书籍列表失败: …」会把真正原因埋掉一层。
      rethrow;
    }
  }

  /// 按详情页解析（对应原项目 Line 154-191）
  static Future<SearchBook?> _parseAsDetailPage(
    BookSource source,
    AnalyzeRule analyzeRule,
    String body,
    String baseUrl,
    String? variable,
    bool isRedirect,
    bool Function(String name, String author, String? kind)? filter,
    AnalyzeUrl? analyzeUrl,
  ) async {
    try {
      // 创建 Book 对象（对应原项目 Line 164-172）
      // 对应原项目: book.bookUrl = if (isRedirect) baseUrl else NetworkUtils.getAbsoluteURL(analyzeUrl.url, analyzeUrl.ruleUrl)
      final String bookUrl;
      if (isRedirect) {
        bookUrl = baseUrl;
      } else if (analyzeUrl != null) {
        bookUrl = NetworkUtils.getAbsoluteURL(
          analyzeUrl.url,
          analyzeUrl.ruleUrl,
        );
      } else {
        bookUrl = baseUrl;
      }

      final book = Book(
        bookUrl: bookUrl,
        tocUrl: baseUrl,
        origin: source.bookSourceUrl,
        originName: source.bookSourceName,
        variable: variable,
      );
      book.originOrder = source.customOrder;
      book.type = source.getBookType();

      // 设置规则数据（对应原项目 analyzeRule.setRuleData(book)）
      analyzeRule.setRuleData(book);

      // 解析书籍信息（直接修改 book 对象）
      // 对齐原项目 BookList.kt Line 175-183: canReName = false
      // getInfoItem 中按详情页解析时不允许重命名（canReName=false），
      // 仅当 ruleBookInfo.canReName 规则存在时才允许（mCanReName = false && canReName规则 = false）
      // 由于 book 是新建对象（name/author 为空），mCanReName || book.name.isEmpty 仍为 true，会正常更新字段
      await BookInfoParser.parseBookInfo(
        source: source,
        book: book,
        html: body,
        baseUrl: baseUrl,
        redirectUrl: baseUrl,
        canReName: false,
      );

      // 过滤器检查（对应原项目 Line 184-186）
      if (filter != null && !filter(book.name, book.author, null)) {
        return null;
      }

      // 转换为 SearchBook（对应原项目 Line 188）
      if (book.name.isNotEmpty) {
        return book.toSearchBook();
      }

      return null;
    } catch (e) {
      Debug.log(sourceUrl: source.bookSourceUrl, msg: '按详情页解析失败: $e');
      return null;
    }
  }

  /// 解析搜索项
  static Future<SearchBook?> _parseSearchItem(
    BookSource source,
    AnalyzeRule analyzeRule,
    dynamic item,
    String baseUrl,
    String? variable,
    bool log,
    bool Function(String name, String author, String? kind)? filter, {
    required List<SourceRule> nameRules,
    required List<SourceRule> bookUrlRules,
    required List<SourceRule> authorRules,
    required List<SourceRule> coverUrlRules,
    required List<SourceRule> introRules,
    required List<SourceRule> kindRules,
    required List<SourceRule> lastChapterRules,
    required List<SourceRule> wordCountRules,
  }) async {
    try {
      final searchBook = SearchBook(variable: variable);
      searchBook.type = source.getBookType();
      searchBook.origin = source.bookSourceUrl;
      searchBook.originName = source.bookSourceName;
      searchBook.originOrder = source.customOrder;

      // 设置规则数据
      analyzeRule.setRuleData(searchBook);
      analyzeRule.setContent(item);

      // 获取书名（对应原项目 Line 220）
      Debug.log(sourceUrl: source.bookSourceUrl, msg: '┌获取书名', print: log);
      searchBook.name = BookHelp.formatBookName(
        await analyzeRule.getStringFromRulesAsync(nameRules),
      );
      Debug.log(
        sourceUrl: source.bookSourceUrl,
        msg: '└${searchBook.name}',
        print: log,
      );

      if (searchBook.name.isEmpty) {
        return null;
      }

      // 获取作者（对应原项目 Line 225）
      Debug.log(sourceUrl: source.bookSourceUrl, msg: '┌获取作者', print: log);
      searchBook.author = BookHelp.formatBookAuthor(
        await analyzeRule.getStringFromRulesAsync(authorRules),
      );
      Debug.log(
        sourceUrl: source.bookSourceUrl,
        msg: '└${searchBook.author}',
        print: log,
      );

      // 获取分类（上游在过滤前解析 kind，精确搜索才能按分类命中）
      Debug.log(sourceUrl: source.bookSourceUrl, msg: '┌获取分类', print: log);
      try {
        final kinds = await analyzeRule.getStringListFromRulesAsync(kindRules);
        searchBook.kind = kinds?.join(',');
        Debug.log(
          sourceUrl: source.bookSourceUrl,
          msg: '└${searchBook.kind ?? ""}',
          print: log,
        );
      } catch (e) {
        Debug.log(sourceUrl: source.bookSourceUrl, msg: '└$e', print: log);
      }

      // 过滤器检查（对应上游 BookList.kt:234）
      if (filter != null &&
          !filter(searchBook.name, searchBook.author, searchBook.kind)) {
        return null;
      }

      // 获取字数（对应原项目 Line 242）
      Debug.log(sourceUrl: source.bookSourceUrl, msg: '┌获取字数', print: log);
      try {
        final wordCountStr = await analyzeRule.getStringFromRulesAsync(
          wordCountRules,
        );
        searchBook.wordCount = StringUtils.wordCountFormatFromString(
          wordCountStr,
        );
        Debug.log(
          sourceUrl: source.bookSourceUrl,
          msg: '└${searchBook.wordCount}',
          print: log,
        );
      } catch (e) {
        Debug.log(sourceUrl: source.bookSourceUrl, msg: '└$e', print: log);
      }

      // 获取最新章节
      Debug.log(sourceUrl: source.bookSourceUrl, msg: '┌获取最新章节', print: log);
      try {
        searchBook.latestChapterTitle = await analyzeRule
            .getStringFromRulesAsync(lastChapterRules);
        Debug.log(
          sourceUrl: source.bookSourceUrl,
          msg: '└${searchBook.latestChapterTitle}',
          print: log,
        );
      } catch (e) {
        Debug.log(sourceUrl: source.bookSourceUrl, msg: '└$e', print: log);
      }

      // 获取简介
      Debug.log(sourceUrl: source.bookSourceUrl, msg: '┌获取简介', print: log);
      try {
        final intro = await analyzeRule.getStringFromRulesAsync(introRules);
        // 对齐上游 BookList.kt:260 使用 formatIntro（简介不补段首缩进）
        searchBook.intro = HtmlFormatter.formatIntro(intro);
        Debug.log(
          sourceUrl: source.bookSourceUrl,
          msg: '└${searchBook.intro}',
          print: log,
        );
      } catch (e) {
        Debug.log(sourceUrl: source.bookSourceUrl, msg: '└$e', print: log);
      }

      // 获取封面链接
      Debug.log(sourceUrl: source.bookSourceUrl, msg: '┌获取封面链接', print: log);
      try {
        // `isUrl: true` 不能少：列表项的封面规则常写成 `img@src`，条目内可能
        // 同时有封面与占位图（如 `xs_use.png`），不传就会拼成多行。
        // 上游 `BookList.kt` 对封面同样传了 isUrl。同函数下面的 bookUrl 也传了。
        final coverUrl = await analyzeRule.getStringFromRulesAsync(
          coverUrlRules,
          isUrl: true,
        );
        if (coverUrl.isNotEmpty) {
          searchBook.coverUrl = NetworkUtils.getAbsoluteURL(baseUrl, coverUrl);
        }
        Debug.log(
          sourceUrl: source.bookSourceUrl,
          msg: '└${searchBook.coverUrl ?? ""}',
          print: log,
        );
      } catch (e) {
        Debug.log(sourceUrl: source.bookSourceUrl, msg: '└$e', print: log);
      }

      // 获取详情页链接
      Debug.log(sourceUrl: source.bookSourceUrl, msg: '┌获取详情页链接', print: log);
      searchBook.bookUrl = await analyzeRule.getStringFromRulesAsync(
        bookUrlRules,
        isUrl: true,
      );
      if (searchBook.bookUrl.isEmpty) {
        searchBook.bookUrl = baseUrl;
      }
      Debug.log(
        sourceUrl: source.bookSourceUrl,
        msg: '└${searchBook.bookUrl}',
        print: log,
      );

      return searchBook;
    } catch (e) {
      Debug.log(sourceUrl: source.bookSourceUrl, msg: '解析搜索项失败: $e');
      return null;
    }
  }

  /// 验证发现页 JSON 格式（对应原项目 checkExploreJson）
  ///
  /// [source] 书源对象
  ///
  /// 返回: JSON 格式是否有效
  static bool validateExploreJson(BookSource source) {
    final json = source.exploreKindsJson();
    return json.isNotEmpty;
  }

  /// 过滤书籍列表
  static List<SearchBook> filterBooks(
    List<SearchBook> books, {
    String? keyword,
    bool Function(String name, String author, String? kind)? filter,
  }) {
    if (filter == null) return books;

    return books.where((book) {
      return filter(book.name, book.author, book.kind);
    }).toList();
  }

  /// 去重书籍列表
  static List<SearchBook> removeDuplicates(List<SearchBook> books) {
    final seen = <String>{};
    final result = <SearchBook>[];

    for (final book in books) {
      if (!seen.contains(book.bookUrl)) {
        seen.add(book.bookUrl);
        result.add(book);
      }
    }

    return result;
  }

  /// 排序书籍列表
  static List<SearchBook> sortBooks(
    List<SearchBook> books, {
    bool byRelevance = true,
  }) {
    if (byRelevance) {
      // 按相关度排序（保持原顺序，因为搜索结果已经按相关度排序）
      return List.from(books);
    }

    // 按名称排序
    return List.from(books)..sort((a, b) => a.name.compareTo(b.name));
  }

  /// 检查发现页 JSON 格式（对应原项目 Line 291-306）
  static void _checkExploreJson(BookSource source) {
    // 如果没有 Debug 回调，直接返回
    if (Debug.callback == null) {
      return;
    }

    final json = source.exploreKindsJson();
    if (json.isEmpty) {
      return;
    }

    // 使用严格的 JSON 解析验证（对应原项目 GSONStrict.fromJsonArray）
    final strictResult = JsonExtensions.fromJsonArrayStrict(json);

    if (strictResult.isOk) {
      // 严格模式解析成功，JSON 格式正确
      return;
    }

    // 严格模式失败，尝试宽松解析（使用 dart:convert）
    try {
      final decoded = jsonDecode(json);
      if (decoded is List) {
        // 宽松模式成功，说明 JSON 格式不规范
        Debug.log(sourceUrl: '', msg: '≡发现地址规则 JSON 格式不规范，请改为规范格式');
      }
    } catch (e) {
      // 两种模式都失败，JSON 格式完全错误
      Debug.log(sourceUrl: '', msg: '≡发现地址规则 JSON 格式错误: $e');
    }
  }
}
