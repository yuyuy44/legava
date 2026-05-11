/// 书籍信息解析 - 对应原 Android 项目的 model/webBook/BookInfo.kt
///
/// 负责从书源规则解析书籍详细信息
library;

import '../../data/entities/book.dart';
import '../../data/entities/book_source.dart';
import '../analyze_rule/analyze_rule_tool.dart';
import '../../helpers/html_formatter.dart';
import '../../utils/network_utils.dart';
import '../../utils/string_utils.dart';

/// 书籍信息解析器
class BookInfoParser {
  /// 解析书籍详情
  static Future<Book?> parseBookInfo({
    required BookSource source,
    required String bookUrl,
    required String html,
    String? baseUrl,
    String? redirectUrl,
    bool canReName = true,
  }) async {
    try {
      if (html.isEmpty) {
        throw Exception('HTML内容为空');
      }

      final actualBaseUrl = baseUrl ?? bookUrl;
      final actualRedirectUrl = redirectUrl ?? actualBaseUrl;

      // 创建Book对象
      final book = Book(
        bookUrl: bookUrl,
        tocUrl: bookUrl,
        origin: source.bookSourceUrl,
        originName: source.bookSourceName,
        name: '',
        author: '',
        type: 0,
      );

      // 创建AnalyzeRule实例
      final analyzeRule = AnalyzeRule(ruleData: book, source: source);
      analyzeRule.setContent(html);
      analyzeRule.setBaseUrl(actualBaseUrl);
      analyzeRule.setRedirectUrl(actualRedirectUrl);

      // 执行解析
      await _analyzeBookInfo(
        book,
        html,
        analyzeRule,
        source,
        actualBaseUrl,
        actualRedirectUrl,
        canReName,
      );

      // 验证书籍信息
      if (book.name.isEmpty) {
        return null;
      }

      return book;
    } catch (e) {
      throw Exception('解析书籍详情失败: $e');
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

    // 执行初始化规则
    if (infoRule.init != null && infoRule.init!.isNotEmpty) {
      print('≡执行详情页初始化规则');
      final initContent = analyzeRule.getElement(infoRule.init!);
      analyzeRule.setContent(initContent);
    }

    final mCanReName = canReName && (infoRule.canReName?.isNotEmpty ?? false);

    // 获取书名
    print('┌获取书名');
    final name = _formatBookName(analyzeRule.getString(infoRule.name ?? ''));
    if (name.isNotEmpty && (mCanReName || book.name.isEmpty)) {
      book.name = name;
    }
    print('└$name');

    // 获取作者
    print('┌获取作者');
    final author = _formatBookAuthor(
      analyzeRule.getString(infoRule.author ?? ''),
    );
    if (author.isNotEmpty && (mCanReName || book.author.isEmpty)) {
      book.author = author;
    }
    print('└$author');

    // 获取分类
    print('┌获取分类');
    try {
      final kinds = analyzeRule.getStringList(infoRule.kind ?? '');
      final kindStr = kinds?.join(',');
      if (kindStr != null && kindStr.isNotEmpty) {
        book.kind = kindStr;
      }
      print('└${kindStr ?? ""}');
    } catch (e) {
      print('└$e');
    }

    // 获取字数
    print('┌获取字数');
    try {
      final wordCountStr = analyzeRule.getString(infoRule.wordCount ?? '');
      final formattedWordCount = StringUtils.wordCountFormatFromString(
        wordCountStr,
      );
      if (formattedWordCount.isNotEmpty) {
        book.wordCount = formattedWordCount;
      }
      print('└$formattedWordCount');
    } catch (e) {
      print('└$e');
    }

    // 获取最新章节
    print('┌获取最新章节');
    try {
      final lastChapter = analyzeRule.getString(infoRule.lastChapter ?? '');
      if (lastChapter.isNotEmpty) {
        book.latestChapterTitle = lastChapter;
      }
      print('└$lastChapter');
    } catch (e) {
      print('└$e');
    }

    // 获取简介
    print('┌获取简介');
    try {
      final intro = analyzeRule.getString(infoRule.intro ?? '');
      final formattedIntro = HtmlFormatter.format(intro);
      if (formattedIntro.isNotEmpty) {
        book.intro = formattedIntro;
      }
      print('└$formattedIntro');
    } catch (e) {
      print('└$e');
    }

    // 获取封面链接
    print('┌获取封面链接');
    try {
      final coverUrl = analyzeRule.getString(infoRule.coverUrl ?? '');
      if (coverUrl.isNotEmpty) {
        book.coverUrl = NetworkUtils.getAbsoluteURL(redirectUrl, coverUrl);
      }
      print('└${book.coverUrl ?? ""}');
    } catch (e) {
      print('└$e');
    }

    // 获取目录链接（如果不是web文件）
    if (!book.isWebFile) {
      print('┌获取目录链接');
      book.tocUrl = analyzeRule.getString(infoRule.tocUrl ?? '', isUrl: true);
      if (book.tocUrl.isEmpty) {
        book.tocUrl = baseUrl;
      }
      if (book.tocUrl == baseUrl) {
        // 保存tocHtml
        book.tocHtml = body;
      }
      print('└${book.tocUrl}');
    } else {
      // Web文件，获取下载链接
      print('┌获取文件下载链接');
      final downloadUrls = analyzeRule.getStringList(
        infoRule.downloadUrls ?? '',
        isUrl: true,
      );
      if (downloadUrls == null || downloadUrls.isEmpty) {
        print('└');
        throw Exception('下载链接为空');
      } else {
        print('└${downloadUrls.join("，\n")}');
        // 保存downloadUrls到book
        book.downloadUrls = downloadUrls;
      }
    }
  }

  /// 格式化书名
  static String _formatBookName(String name) {
    return name.trim().replaceAll(RegExp(r'\s+'), ' ');
  }

  /// 格式化作者
  static String _formatBookAuthor(String author) {
    return author.trim().replaceAll(RegExp(r'\s+'), ' ');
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
      return '$wordCount字';
    } else if (wordCount < 100000000) {
      return '${(wordCount / 10000).toStringAsFixed(1)}万字';
    } else {
      return '${(wordCount / 100000000).toStringAsFixed(2)}亿字';
    }
  }
}
