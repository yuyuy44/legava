/// 书籍信息解析 - 对应原 Android 项目的 model/webBook/BookInfo.kt
///
/// 负责从书源规则解析书籍详细信息
library;

import 'package:legava/generated/i18n_keys.dart';
import '../../data/entities/book.dart';
import '../../data/entities/book_source.dart';
import '../../constants/app_pattern.dart';
import '../../helpers/html_formatter.dart';
import '../../utils/network_utils.dart';
import '../../utils/string_utils.dart';
// AppI18n
import '../analyze_rule/analyze_rule_tool.dart';
import '../debug.dart'; // Debug
import 'book_intro.dart'; // BookIntro

/// 书籍信息解析器
class BookInfoParser {
  /// 解析书籍详情
  ///
  /// 与原项目 BookInfo.analyzeBookInfo 对齐
  /// 直接修改传入的 book 对象
  static Future<void> parseBookInfo({
    required BookSource source,
    required Book book,
    required String html,
    required String baseUrl,
    required String redirectUrl,
    bool canReName = true,
  }) async {
    // 对齐上游 BookInfo.kt:36-40：空正文直接抛原始异常（不再包一层
    // 「解析书籍详情失败」，否则调用方/校验服务拿不到真实类型与文案），
    // 并把请求到的 HTML 以 state=20 推给调试面板（详情页源码标签页）。
    if (html.isEmpty) {
      throw Exception(I18nFmt.errorGetWebContent(baseUrl));
    }
    Debug.log(sourceUrl: source.bookSourceUrl, msg: '≡获取成功:$baseUrl');
    Debug.log(sourceUrl: source.bookSourceUrl, msg: html, state: 20);

    // 创建AnalyzeRule实例
    final analyzeRule = AnalyzeRule(ruleData: book, source: source);
    try {
      analyzeRule.setContent(html);
      analyzeRule.setBaseUrl(baseUrl);
      analyzeRule.setRedirectUrl(redirectUrl);

      // 执行解析
      await _analyzeBookInfo(
        book,
        html,
        analyzeRule,
        source,
        baseUrl,
        redirectUrl,
        canReName,
      );
    } finally {
      analyzeRule.dispose();
    }
  }

  /// 执行书籍信息解析
  static Future<void> _analyzeBookInfo(
    Book book,
    String body,
    AnalyzeRule analyzeRule,
    BookSource bookSource,
    String baseUrl,
    String redirectUrl,
    bool canReName,
  ) async {
    final infoRule = bookSource.getBookInfoRule();

    // 执行初始化规则（异步版本，避免主线程同步 JS 求值阻塞）
    if (infoRule.init != null && infoRule.init!.isNotEmpty) {
      Debug.log(sourceUrl: bookSource.bookSourceUrl, msg: '≡执行详情页初始化规则');
      final initContent = await analyzeRule.getElementAsync(infoRule.init!);
      analyzeRule.setContent(initContent);
    }

    final mCanReName = canReName && (infoRule.canReName?.isNotEmpty ?? false);

    // 获取书名
    Debug.log(sourceUrl: bookSource.bookSourceUrl, msg: '┌获取书名');
    final name = _formatBookName(
      await analyzeRule.getStringAsync(infoRule.name ?? ''),
    );
    if (name.isNotEmpty && (mCanReName || book.name.isEmpty)) {
      book.name = name;
    }
    Debug.log(sourceUrl: bookSource.bookSourceUrl, msg: '└$name');

    // 获取作者
    Debug.log(sourceUrl: bookSource.bookSourceUrl, msg: '┌获取作者');
    final author = _formatBookAuthor(
      await analyzeRule.getStringAsync(infoRule.author ?? ''),
    );
    if (author.isNotEmpty && (mCanReName || book.author.isEmpty)) {
      book.author = author;
    }
    Debug.log(sourceUrl: bookSource.bookSourceUrl, msg: '└$author');

    // 获取分类
    Debug.log(sourceUrl: bookSource.bookSourceUrl, msg: '┌获取分类');
    try {
      final kinds = await analyzeRule.getStringListAsync(infoRule.kind ?? '');
      final kindStr = kinds?.join(',');
      if (kindStr != null && kindStr.isNotEmpty) {
        book.kind = kindStr;
      }
      Debug.log(sourceUrl: bookSource.bookSourceUrl, msg: '└${kindStr ?? ""}');
    } catch (e) {
      Debug.log(sourceUrl: bookSource.bookSourceUrl, msg: '└$e');
    }

    // 获取字数
    Debug.log(sourceUrl: bookSource.bookSourceUrl, msg: '┌获取字数');
    try {
      final wordCountStr = await analyzeRule.getStringAsync(
        infoRule.wordCount ?? '',
      );
      final formattedWordCount = StringUtils.wordCountFormatFromString(
        wordCountStr,
      );
      if (formattedWordCount.isNotEmpty) {
        book.wordCount = formattedWordCount;
      }
      Debug.log(
        sourceUrl: bookSource.bookSourceUrl,
        msg: '└$formattedWordCount',
      );
    } catch (e) {
      Debug.log(sourceUrl: bookSource.bookSourceUrl, msg: '└$e');
    }

    // 获取最新章节
    Debug.log(sourceUrl: bookSource.bookSourceUrl, msg: '┌获取最新章节');
    try {
      final lastChapter = await analyzeRule.getStringAsync(
        infoRule.lastChapter ?? '',
      );
      if (lastChapter.isNotEmpty) {
        book.latestChapterTitle = lastChapter;
      }
      Debug.log(sourceUrl: bookSource.bookSourceUrl, msg: '└$lastChapter');
    } catch (e) {
      Debug.log(sourceUrl: bookSource.bookSourceUrl, msg: '└$e');
    }

    // 获取简介
    Debug.log(sourceUrl: bookSource.bookSourceUrl, msg: '┌获取简介');
    try {
      final intro = await analyzeRule.getStringAsync(infoRule.intro ?? '');
      // <usehtml>/<useweb>/<md> 前缀简介必须原样保留：
      // 走 HtmlFormatter.format 会把标签与结构一并洗掉，详情页就只剩纯文本。
      // 对应上游 BookInfo.kt 的前缀判断。
      if (BookIntro.hasPrefix(intro)) {
        final kept = intro.trimLeft();
        if (kept.isNotEmpty) book.intro = kept;
        Debug.log(sourceUrl: bookSource.bookSourceUrl, msg: '└$kept');
      } else {
        // 对齐上游 BookInfo.kt:129 使用 formatIntro（简介不补段首缩进）
      final formattedIntro = HtmlFormatter.formatIntro(intro);
        if (formattedIntro.isNotEmpty) {
          book.intro = formattedIntro;
        }
        Debug.log(sourceUrl: bookSource.bookSourceUrl, msg: '└$formattedIntro');
      }
    } catch (e) {
      Debug.log(sourceUrl: bookSource.bookSourceUrl, msg: '└$e');
    }

    // 获取封面链接
    Debug.log(sourceUrl: bookSource.bookSourceUrl, msg: '┌获取封面链接');
    try {
      // `isUrl: true` 是关键：详情页封面规则常写成 `img@src` 这种不带作用域的
      // 选择器，页面上会命中多个 <img>（站点 logo、推荐位、占位图）。上游
      // `BookInfo.kt` 就是 `getString(coverUrl, isUrl = true)`，走
      // `AnalyzeByJSoup.getString0`——**只取第一个**；漏了它就会拿到
      // "http://.../a.jpg\nhttps://.../xs_use.png" 这种多行值，封面必然失败。
      final coverUrl = await analyzeRule.getStringAsync(
        infoRule.coverUrl ?? '',
        isUrl: true,
      );
      if (coverUrl.isNotEmpty) {
        book.coverUrl = NetworkUtils.getAbsoluteURL(redirectUrl, coverUrl);
      }
      Debug.log(
        sourceUrl: bookSource.bookSourceUrl,
        msg: '└${book.coverUrl ?? ""}',
      );
    } catch (e) {
      Debug.log(sourceUrl: bookSource.bookSourceUrl, msg: '└$e');
    }

    // 获取目录链接（如果不是web文件）
    if (!book.isWebFile) {
      Debug.log(sourceUrl: bookSource.bookSourceUrl, msg: '┌获取目录链接');
      book.tocUrl = await analyzeRule.getStringAsync(
        infoRule.tocUrl ?? '',
        isUrl: true,
      );
      if (book.tocUrl.isEmpty) {
        book.tocUrl = baseUrl;
      }
      if (book.tocUrl == baseUrl) {
        // 保存tocHtml
        book.tocHtml = body;
      }
      Debug.log(sourceUrl: bookSource.bookSourceUrl, msg: '└${book.tocUrl}');
    } else {
      // Web文件，获取下载链接
      Debug.log(sourceUrl: bookSource.bookSourceUrl, msg: '┌获取文件下载链接');
      final downloadUrls = await analyzeRule.getStringListAsync(
        infoRule.downloadUrls ?? '',
        isUrl: true,
      );
      if (downloadUrls == null || downloadUrls.isEmpty) {
        Debug.log(sourceUrl: bookSource.bookSourceUrl, msg: '└');
        throw Exception('下载链接为空');
      } else {
        Debug.log(
          sourceUrl: bookSource.bookSourceUrl,
          msg: '└${downloadUrls.join("，\n")}',
        );
        // 保存downloadUrls到book
        book.downloadUrls = downloadUrls;
      }
    }
  }

  /// 格式化书名
  static String _formatBookName(String name) {
    return name.trim().replaceAll(AppPattern.spaceRegex, ' ');
  }

  /// 格式化作者
  static String _formatBookAuthor(String author) {
    return author.trim().replaceAll(AppPattern.spaceRegex, ' ');
  }

  /// 更新书籍信息
  static Book updateBookInfo(Book book, Map<String, String?> updates) {
    return book.copyWith(
      name: updates['name'] ?? book.name,
      author: updates['author'] ?? book.author,
      coverUrl: updates['coverUrl'],
      intro: updates['intro'],
      kind: updates['kind'],
    );
  }

  /// 验证书籍信息完整性
  static bool validateBookInfo(Book book) {
    return book.name.isNotEmpty &&
        book.author.isNotEmpty &&
        book.bookUrl.isNotEmpty;
  }

  /// 格式化字数
  static String formatWordCount(int wordCount) {
    if (wordCount < 10000) {
      return I18nFmt.wordCountCharArg(wordCount);
    } else if (wordCount < 100000000) {
      return I18nFmt.wordCountWanArg((wordCount / 10000).toStringAsFixed(1),);
    } else {
      return I18nFmt.wordCountYiArg((wordCount / 100000000).toStringAsFixed(2),);
    }
  }
}
