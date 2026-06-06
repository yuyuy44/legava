/// 章节内容解析 - 对应原 Android 项目的 model/webBook/BookContent.kt
///
/// 负责从书源规则解析章节内容
library;

import '../../data/entities/book.dart';
import '../../data/entities/book_chapter.dart';
import '../../data/entities/book_source.dart'; // BookSource (包含ContentRule)
import '../analyze_rule/analyze_rule_tool.dart'; // AnalyzeRule
import '../analyze_rule/analyze_rule.dart'; // AnalyzeUrl (通过export)
import '../../helpers/html_formatter.dart';
import '../../utils/network_utils.dart';
import '../../helpers/book/book_help.dart'; // BookHelp
import '../../helpers/config/app_config.dart'; // AppConfig
import '../../data/app_database.dart'; // appDb
import '../../models/debug.dart'; // Debug
import 'package:semaphore/semaphore.dart'; // LocalSemaphore

/// BookSource扩展 - 添加getContentRule方法
extension ContentRuleExtension on BookSource {
  /// 获取内容规则（对应原项目 bookSource.getContentRule()）
  Map<String, String?> getContentRuleMap() {
    final ContentRule rule = ruleContent ?? ContentRule();
    return {
      'content': rule.content,
      'title': rule.title,
      'nextContentUrl': rule.nextContentUrl,
      'replaceRegex': rule.replaceRegex,
      'webJs': rule.webJs,
      'sourceRegex': rule.sourceRegex,
      'imageStyle': rule.imageStyle,
      'imageDecode': rule.imageDecode,
      'payAction': rule.payAction,
    };
  }
}

/// 章节内容解析器
class BookContentParser {
  /// 解析章节内容
  static Future<String> parseContent({
    required BookSource source,
    required Book book,
    required BookChapter chapter,
    required String baseUrl,
    required String redirectUrl,
    required String html,
    String? nextChapterUrl,
    bool needSave = true,
  }) async {
    try {
      if (html.isEmpty) {
        throw Exception('HTML内容为空');
      }

      Debug.log(sourceUrl: source.bookSourceUrl, msg: '≡获取成功:$baseUrl');
      Debug.log(sourceUrl: source.bookSourceUrl, msg: html, state: 40);

      // 获取下一章URL（对应原项目 Line 50-55）
      final mNextChapterUrl = nextChapterUrl?.isNotEmpty == true
          ? nextChapterUrl
          : await _getNextChapterUrlFromDb(book, chapter);

      final contentList = <String>[];
      final nextUrlList = [redirectUrl];

      // 获取内容规则
      final contentRule = source.getContentRuleMap();

      // 创建AnalyzeRule实例
      final analyzeRule = AnalyzeRule(ruleData: book, source: source);
      analyzeRule.setContent(html);
      analyzeRule.setBaseUrl(baseUrl);
      analyzeRule.setRedirectUrl(redirectUrl);
      analyzeRule.setChapter(chapter);
      analyzeRule.setNextChapterUrl(mNextChapterUrl);

      // 解析标题（如果规则存在）
      final titleRule = contentRule['title'];
      if (titleRule != null && titleRule.isNotEmpty) {
        try {
          final title = analyzeRule.getString(titleRule);
          if (title.isNotEmpty) {
            chapter.title = title;
            chapter.titleMD5 = null;
            // 更新数据库中的章节标题（对应原项目 Line 76）
            try {
              await appDb.bookChapterDao.updateChapter(chapter);
            } catch (e) {
              Debug.log(sourceUrl: source.bookSourceUrl, msg: '更新章节标题失败: $e');
            }
          }
        } catch (e) {
          Debug.log(sourceUrl: source.bookSourceUrl, msg: '获取标题出错: $e');
        }
      }

      // 解析正文内容
      var contentData = await _analyzeContent(
        book,
        baseUrl,
        redirectUrl,
        html,
        contentRule,
        chapter,
        source,
        mNextChapterUrl,
        true, // getNextPageUrl
        true, // printLog
      );

      contentList.add(contentData.$1);

      // 处理分页（对应原项目第83-136行）
      if (contentData.$2.length == 1) {
        var nextUrl = contentData.$2[0];
        while (nextUrl.isNotEmpty && !nextUrlList.contains(nextUrl)) {
          // 检查是否到达下一章
          if (mNextChapterUrl != null &&
              NetworkUtils.getAbsoluteURL(redirectUrl, nextUrl) ==
                  NetworkUtils.getAbsoluteURL(redirectUrl, mNextChapterUrl)) {
            break;
          }

          nextUrlList.add(nextUrl);

          // 请求下一页内容（对应原项目第92-109行）
          try {
            final analyzeUrl = AnalyzeUrl(
              mUrl: nextUrl,
              source: source,
              ruleData: book,
            );
            final res = await analyzeUrl.getStrResponseAwait();

            if (res.body != null && res.body!.isNotEmpty) {
              contentData = await _analyzeContent(
                book,
                nextUrl,
                res.url,
                res.body!,
                contentRule,
                chapter,
                source,
                mNextChapterUrl,
                false, // getNextPageUrl - 递归调用时不再获取下一页
                false, // printLog - 不打印日志
              );
              nextUrl = contentData.$2.isNotEmpty ? contentData.$2[0] : '';
              contentList.add(contentData.$1);
              Debug.log(sourceUrl: source.bookSourceUrl, msg: '第${contentList.length}页完成');
            } else {
              break; // 响应为空，退出循环
            }
          } catch (e) {
            Debug.log(sourceUrl: source.bookSourceUrl, msg: '请求下一页失败: $e');
            break;
          }
        }
        Debug.log(sourceUrl: source.bookSourceUrl, msg: '◇本章总页数:${nextUrlList.length}');
      } else if (contentData.$2.length > 1) {
        Debug.log(sourceUrl: source.bookSourceUrl, msg: '◇并发解析正文,总页数:${contentData.$2.length}');

        // 受控并发解析多个分页URL（对应原项目 mapAsync(threadCount) 逻辑）
        final threadCount = AppConfig.instance.threadCount;
        final semaphore = LocalSemaphore(threadCount);
        final futures = <Future<String>>[];

        for (final urlStr in contentData.$2) {
          await semaphore.acquire();
          futures.add(_fetchContentPage(
            urlStr: urlStr,
            source: source,
            book: book,
            contentRule: contentRule,
            chapter: chapter,
            mNextChapterUrl: mNextChapterUrl,
            semaphore: semaphore,
          ));
        }

        final results = await Future.wait(futures);
        for (final result in results) {
          if (result.isNotEmpty) {
            contentList.add(result);
          }
        }
      }

      // 合并所有内容页
      var contentStr = contentList.join('\n');

      // 全文替换（对应原项目第139-144行）
      final replaceRegex = contentRule['replaceRegex'];
      if (replaceRegex != null && replaceRegex.isNotEmpty) {
        // 1. 按行分割并去除首尾空白
        final lines = contentStr
            .split('\n')
            .map((line) => line.trim())
            .toList();
        contentStr = lines.join('\n');

        // 2. 使用规则进行替换
        try {
          contentStr = analyzeRule.getString(
            replaceRegex,
            mContent: contentStr,
          );
        } catch (e) {
          Debug.log(sourceUrl: source.bookSourceUrl, msg: '正则替换出错: $e');
        }

        // 3. 再次按行分割，每行前添加两个空格（中文缩进）
        final indentedLines = contentStr
            .split('\n')
            .map((line) => ' $line')
            .toList();
        contentStr = indentedLines.join('\n');
      }

      Debug.log(sourceUrl: source.bookSourceUrl, msg: '┌获取章节名称');
      Debug.log(sourceUrl: source.bookSourceUrl, msg: '└${chapter.title}');
      Debug.log(sourceUrl: source.bookSourceUrl, msg: '┌获取正文内容');
      Debug.log(sourceUrl: source.bookSourceUrl, msg: '└\n$contentStr');

      // 检查内容是否为空
      if (!chapter.isVolume && contentStr.trim().isEmpty) {
        throw Exception('内容为空');
      }

      // 保存章节内容（对应原项目 Line 152-154: BookHelp.saveContent）
      if (needSave) {
        await BookHelp.saveContent(source, book, chapter, contentStr);
      }

      return contentStr;
    } catch (e) {
      throw Exception('解析章节内容失败: $e');
    }
  }

  /// 受控并发获取分页内容（对应原项目 mapAsync(threadCount) 逻辑）
  static Future<String> _fetchContentPage({
    required String urlStr,
    required BookSource source,
    required Book book,
    required Map<String, String?> contentRule,
    required BookChapter chapter,
    required String? mNextChapterUrl,
    required LocalSemaphore semaphore,
  }) async {
    try {
      final analyzeUrl = AnalyzeUrl(
        mUrl: urlStr,
        source: source,
        ruleData: book,
      );
      final res = await analyzeUrl.getStrResponseAwait();

      if (res.body != null && res.body!.isNotEmpty) {
        final pageContent = await _analyzeContent(
          book,
          urlStr,
          res.url,
          res.body!,
          contentRule,
          chapter,
          source,
          mNextChapterUrl,
          false, // getNextPageUrl - 不再获取下一页
          false, // printLog - 不打印日志
        );
        return pageContent.$1;
      }
      return '';
    } catch (e) {
      Debug.log(sourceUrl: source.bookSourceUrl, msg: '并发请求分页失败 ($urlStr): $e');
      return '';
    } finally {
      semaphore.release();
    }
  }

  /// 执行内容解析
  static Future<(String, List<String>)> _analyzeContent(
    Book book,
    String baseUrl,
    String redirectUrl,
    String body,
    Map<String, String?> contentRule,
    BookChapter chapter,
    BookSource bookSource,
    String? nextChapterUrl,
    bool getNextPageUrl,
    bool printLog,
  ) async {
    final analyzeRule = AnalyzeRule(ruleData: book, source: bookSource);
    analyzeRule.setContent(body);
    analyzeRule.setBaseUrl(baseUrl);
    analyzeRule.setRedirectUrl(redirectUrl);
    analyzeRule.setNextChapterUrl(nextChapterUrl);
    analyzeRule.setChapter(chapter);

    final nextUrlList = <String>[];

    // 获取正文
    var content = analyzeRule.getString(contentRule['content'] ?? '');

    // 格式化HTML（保持图片）- 对应原项目 HtmlFormatter.formatKeepImg
    content = HtmlFormatter.formatKeepImg(content, redirectUrl: redirectUrl);

    // 解码HTML实体
    if (content.contains('&')) {
      content = _unescapeHtml(content);
    }

    // 获取下一页链接
    if (getNextPageUrl) {
      final nextUrlRule = contentRule['nextContentUrl'];
      if (nextUrlRule != null && nextUrlRule.isNotEmpty) {
        if (printLog) Debug.log(sourceUrl: bookSource.bookSourceUrl, msg: '┌获取正文下一页链接');
        final nextUrls = analyzeRule.getStringList(nextUrlRule, isUrl: true);
        if (nextUrls != null) {
          nextUrlList.addAll(nextUrls);
        }
        if (printLog) Debug.log(sourceUrl: bookSource.bookSourceUrl, msg: '└${nextUrlList.join("，")}');
      }
    }

    return (content, nextUrlList);
  }

  /// 解码HTML实体
  static String _unescapeHtml(String html) {
    return html
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'");
  }

  /// 从数据库获取下一章URL（对应原项目 Line 50-55）
  static Future<String?> _getNextChapterUrlFromDb(
    Book book,
    BookChapter currentChapter,
  ) async {
    try {
      // 先尝试获取下一章（index + 1）
      final nextChapter = await appDb.bookChapterDao.getChapterByIndex(
        book.bookUrl,
        currentChapter.index + 1,
      );

      if (nextChapter != null && nextChapter.url.isNotEmpty) {
        return nextChapter.url;
      }

      // 如果下一章不存在，返回第一章的URL（作为后备）
      final firstChapter = await appDb.bookChapterDao.getChapterByIndex(
        book.bookUrl,
        0,
      );

      return firstChapter?.url;
    } catch (e) {
      Debug.log(sourceUrl: '', msg: '获取下一章URL失败: $e');
      return null;
    }
  }

  /// 清理内容
  static String cleanContent(String content) {
    var cleaned = content;

    // 移除HTML标签
    cleaned = cleaned.replaceAll(RegExp(r'<[^>]*>'), '');

    // 解码HTML实体
    cleaned = cleaned.replaceAll('&nbsp;', ' ');
    cleaned = cleaned.replaceAll('&lt;', '<');
    cleaned = cleaned.replaceAll('&gt;', '>');
    cleaned = cleaned.replaceAll('&amp;', '&');
    cleaned = cleaned.replaceAll('&quot;', '"');

    // 规范化换行
    cleaned = cleaned.replaceAll(RegExp(r'\r\n?'), '\n');
    cleaned = cleaned.replaceAll(RegExp(r'\n{3,}'), '\n\n');

    // 移除首尾空白
    cleaned = cleaned.trim();

    return cleaned;
  }

  /// 替换内容中的广告
  static String replaceAds(String content, List<String> adPatterns) {
    var cleaned = content;

    for (final pattern in adPatterns) {
      cleaned = cleaned.replaceAll(RegExp(pattern, multiLine: true), '');
    }

    return cleaned;
  }

  /// 分段内容
  static List<String> splitParagraphs(String content) {
    return content.split('\n\n').where((p) => p.trim().isNotEmpty).toList();
  }
}
