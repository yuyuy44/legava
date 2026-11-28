/// 章节内容解析 - 对应原 Android 项目的 model/webBook/BookContent.kt
///
/// 负责从书源规则解析章节内容
library;

import 'package:legava/generated/i18n_keys.dart';
import '../../constants/app_pattern.dart';
import '../../data/entities/book.dart';
import '../../data/entities/book_chapter.dart';
import '../../data/entities/book_source.dart'; // BookSource (包含ContentRule)
import '../../exceptions/content_empty_exception.dart'; // ContentEmptyException
import '../../exceptions/no_stack_trace_exception.dart'; // NoStackTraceException
import '../batch_content_context.dart'; // BatchContentContext
import '../analyze_rule/analyze_rule_tool.dart'; // AnalyzeRule
import '../analyze_rule/analyze_rule.dart'; // AnalyzeUrl (通过export)
import '../../helpers/html_formatter.dart';
import '../../utils/network_utils.dart';
import '../../helpers/book/book_help.dart'; // BookHelp
import '../../helpers/config/app_config.dart'; // AppConfig
import '../../data/app_database.dart'; // appDb
import '../../models/debug.dart'; // Debug
import 'package:semaphore/semaphore.dart'; // LocalSemaphore
// AppI18n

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
  // ==================== 静态正则（static final 避免重复编译）====================

  /// HTML 标签（清理内容时移除）
  static final RegExp _htmlTagRegex = RegExp(r'<[^>]*>');

  /// 换行规范化：\r 或 \r\n → \n
  static final RegExp _rnRegex = RegExp(r'\r\n?');

  /// 3 个及以上连续换行 → 2 个
  static final RegExp _multiNewlineRegex = RegExp(r'\n{3,}');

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
    // 对齐上游 BookContent.kt:51-53：空正文直接抛原始异常（不包装）
    if (html.isEmpty) {
      throw Exception(I18nFmt.errorGetWebContent(baseUrl));
    }

    // 请求前的缓存版本令牌（对应上游 saveToken）：
    // 若解析期间别的任务已写入本章正文，本次写入会被判过期。
    final saveToken = BookHelp.contentSaveToken(book, chapter);

    try {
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
      try {
      analyzeRule.setContent(html);
      analyzeRule.setBaseUrl(baseUrl);
      analyzeRule.setRedirectUrl(redirectUrl);
      analyzeRule.setChapter(chapter);
      analyzeRule.setNextChapterUrl(mNextChapterUrl);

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
            // 对齐上游 BookContent.kt:92 `getStrResponseAwait(jsStr = webJs)`：
            // 需要 JS 渲染的分页源，第 2 页起否则拿到空壳 HTML。
            final res = await analyzeUrl.getStrResponseAwait(
              jsStr: contentRule['webJs'],
            );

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

      // 副内容（对应上游 BookContent.kt:131-168 subContent）
      //
      // 三种用途：
      // - 在线文本：直接拼在正文后面；
      // - 音频书：作为歌词写入章节变量；
      // - 视频书：作为弹幕写入章节变量。
      final subContentRule = contentRule['subContent'];
      if (subContentRule != null && subContentRule.trim().isNotEmpty) {
        try {
          var rawContent = await analyzeRule.getStringAsync(subContentRule);
          if (book.isOnLineTxt) {
            contentList.add(rawContent);
          } else {
            var subContent = rawContent.trim();
            // 内容是 URL 时再请求一次（歌词/弹幕常单独放一个文件）
            if (subContent.toLowerCase().startsWith('http')) {
              final subRes = await AnalyzeUrl(
                mUrl: subContent,
                source: source,
                ruleData: book,
              ).getStrResponseAwait();
              subContent = subRes.body ?? '';
            }
            if (book.isAudio) {
              chapter.putVariable('lyric', subContent);
              Debug.log(sourceUrl: source.bookSourceUrl, msg: '┌获取副文歌词');
              Debug.log(sourceUrl: source.bookSourceUrl, msg: '└\n$subContent');
            } else if (book.isVideo) {
              chapter.putVariable('danmaku', subContent);
              Debug.log(sourceUrl: source.bookSourceUrl, msg: '┌获取副文弹幕');
              Debug.log(sourceUrl: source.bookSourceUrl, msg: '└\n$subContent');
            }
          }
        } catch (e) {
          Debug.log(sourceUrl: source.bookSourceUrl, msg: '获取副文出错, $e');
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
          contentStr = await analyzeRule.getStringAsync(
            replaceRegex,
            mContent: contentStr,
          );
        } catch (e) {
          Debug.log(sourceUrl: source.bookSourceUrl, msg: '正则替换出错: $e');
        }

        // 3. 只有在线文本才补两个全角空格缩进（对应上游 `if (book.isOnLineTxt)`）：
        //    无条件缩进会让本地书籍/音频等再叠一层排版缩进。
        if (book.isOnLineTxt) {
          final indentedLines = contentStr
              .split('\n')
              .map((line) => '\u3000\u3000$line')
              .toList();
          contentStr = indentedLines.join('\n');
        }
      }

      // 章节名称（对齐上游：先正文再标题，标题规则可能依赖正文内容）
      final titleRule = contentRule['title'];
      if (titleRule != null && titleRule.trim().isNotEmpty) {
        String? title;
        try {
          title = await analyzeRule.getStringAsync(titleRule);
        } catch (e) {
          Debug.log(sourceUrl: source.bookSourceUrl, msg: '获取标题出错, $e');
        }
        if (title != null && title.trim().isNotEmpty) {
          // 标题末尾可能带段评图/视频封面（对应上游 AppPattern.imgRegex）
          final imgMatch = AppPattern.imgRegex.firstMatch(title);
          if (imgMatch != null) {
            final text = imgMatch.group(1) ?? '';
            title = text.isNotEmpty ? text : chapter.title;
            chapter.putVariable('imgUrl', imgMatch.group(2));
          }
          chapter.title = title;
          chapter.titleMD5 = null;
          try {
            await appDb.bookChapterDao.updateChapter(chapter);
          } catch (e) {
            Debug.log(sourceUrl: source.bookSourceUrl, msg: '更新章节标题失败: $e');
          }
        }
      }

      Debug.log(sourceUrl: source.bookSourceUrl, msg: '┌获取章节名称');
      Debug.log(sourceUrl: source.bookSourceUrl, msg: '└${chapter.title}');
      Debug.log(sourceUrl: source.bookSourceUrl, msg: '┌获取正文内容');
      Debug.log(sourceUrl: source.bookSourceUrl, msg: '└\n$contentStr');

      // 检查内容是否为空
      if (!chapter.isVolume && contentStr.trim().isEmpty) {
        throw const ContentEmptyException('内容为空');
      }

      // 保存章节内容（对应原项目 Line 152-154: BookHelp.saveContent）
      if (needSave) {
        final saved = await BookHelp.saveContent(
          source,
          book,
          chapter,
          contentStr,
          token: saveToken,
        );
        // 对应上游：写入时发现缓存版本已变 → 抛「正文缓存已更新,请重试」，
        // 否则两路下载会相互覆盖、静默丢正文。
        if (!saved && !BookHelp.isContentSaveCurrent(saveToken)) {
          throw const NoStackTraceException('正文缓存已更新,请重试');
        }
      }

      return contentStr;
      } finally {
        analyzeRule.dispose();
      }
    } catch (e) {
      // 对齐上游：`ContentEmptyException` / `NoStackTraceException` 原样抛出。
      // 上层（校验书源/换源/阅读器）靠它区分「正文为空」「缓存已更新」与其他失败，
      // 包成通用 Exception 会让这些契约永久失效。
      if (e is ContentEmptyException) rethrow;
      if (e is NoStackTraceException) rethrow;
      throw Exception(I18nFmt.parseChapterContentFailed(e));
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
    try {
    analyzeRule.setContent(body);
    analyzeRule.setBaseUrl(baseUrl);
    analyzeRule.setRedirectUrl(redirectUrl);
    analyzeRule.setNextChapterUrl(nextChapterUrl);
    analyzeRule.setChapter(chapter);

    final nextUrlList = <String>[];

    // 获取正文 - 对应原项目 analyzeRule.getString(contentRule.content, unescape = false)
    // unescape=false 避免在规则解析阶段错误解码HTML实体，后续由 _unescapeHtml 统一处理
    var content = await analyzeRule.getStringAsync(contentRule['content'] ?? '', unescape: false);

    // 音频/视频书获取的是链接，不需要 HTML 净化（对应上游 `if (!book.isAudio && !book.isVideo)`）
    if (!book.isAudio && !book.isVideo) {
      // `<usehtml>…</usehtml>` 内的富文本要原样保留：
      // 先换成占位符，净化完再换回来（对应上游 ContentProcessor.kt:195
      // 的 AppConfig.adaptSpecialStyle 分支）。开关关闭时不做占位保护。
      final useHtmlMap = <String, String>{};
      if (AppConfig.instance.adaptSpecialStyle) {
        content = content.replaceAllMapped(AppPattern.useHtmlRegex, (match) {
          final placeholder = '{usehtml_${useHtmlMap.length}}';
          useHtmlMap[placeholder] = match.group(0)!;
          return placeholder;
        });
      }

      // 格式化HTML（保持图片）- 对应原项目 HtmlFormatter.formatKeepImg
      content = HtmlFormatter.formatKeepImg(content, redirectUrl: redirectUrl);

      // 解码HTML实体
      if (content.contains('&')) {
        content = _unescapeHtml(content);
      }

      for (final entry in useHtmlMap.entries) {
        content = content.replaceAll(entry.key, entry.value);
      }
    }

    // 获取下一页链接
    if (getNextPageUrl) {
      final nextUrlRule = contentRule['nextContentUrl'];
      if (nextUrlRule != null && nextUrlRule.isNotEmpty) {
        if (printLog) Debug.log(sourceUrl: bookSource.bookSourceUrl, msg: '┌获取正文下一页链接');
        final nextUrls = await analyzeRule.getStringListAsync(nextUrlRule, isUrl: true);
        if (nextUrls != null) {
          nextUrlList.addAll(nextUrls);
        }
        if (printLog) Debug.log(sourceUrl: bookSource.bookSourceUrl, msg: '└${nextUrlList.join("，")}');
      }
    }

    return (content, nextUrlList);
    } finally {
      analyzeRule.dispose();
    }
  }

  /// 解码HTML实体（对应原项目 StringEscapeUtils.unescapeHtml4）
  ///
  /// 支持完整的 HTML4 实体集：
  /// - 数字实体引用：&#123; 和 &#x1A;
  /// - 命名实体引用：&nbsp;, &lt;, &gt;, &amp;, &quot;, &apos;, &copy; 等 200+ 个 HTML4 实体
  static String _unescapeHtml(String html) {
    final result = StringBuffer();
    int i = 0;
    while (i < html.length) {
      if (html[i] == '&' && i + 1 < html.length) {
        // 尝试找到分号结束
        int semiIndex = html.indexOf(';', i + 1);
        if (semiIndex != -1 && semiIndex - i <= 12) {
          // 实体长度一般不超过12
          final entity = html.substring(i, semiIndex + 1);
          final decoded = _decodeEntity(entity);
          if (decoded != null) {
            result.write(decoded);
            i = semiIndex + 1;
            continue;
          }
        }
      }
      result.write(html[i]);
      i++;
    }
    return result.toString();
  }

  /// 解码单个HTML实体
  static String? _decodeEntity(String entity) {
    if (entity.length < 3 || !entity.endsWith(';')) return null;

    final content = entity.substring(1, entity.length - 1); // 去掉 & 和 ;

    // 数字实体引用 &#123; 或 &#x1A;
    if (content.startsWith('#')) {
      final numPart = content.substring(1);
      if (numPart.isEmpty) return null;
      int? codePoint;
      if (numPart.toLowerCase().startsWith('x')) {
        // 十六进制 &#x1A;
        codePoint = int.tryParse(numPart.substring(1), radix: 16);
      } else {
        // 十进制 &#123;
        codePoint = int.tryParse(numPart, radix: 10);
      }
      if (codePoint != null && codePoint > 0 && codePoint <= 0x10FFFF) {
        return String.fromCharCode(codePoint);
      }
      return null;
    }

    // 命名实体引用 - 查表
    final codePoint = _htmlEntityMap[content];
    if (codePoint != null) {
      return String.fromCharCode(codePoint);
    }
    return null;
  }

  /// HTML4 命名实体映射表（对应 org.apache.commons.text.StringEscapeUtils.unescapeHtml4 支持的实体集）
  static const Map<String, int> _htmlEntityMap = {
    // ISO 8859-1 symbols
    'nbsp': 0x00A0,
    'iexcl': 0x00A1,
    'cent': 0x00A2,
    'pound': 0x00A3,
    'curren': 0x00A4,
    'yen': 0x00A5,
    'brvbar': 0x00A6,
    'sect': 0x00A7,
    'uml': 0x00A8,
    'copy': 0x00A9,
    'ordf': 0x00AA,
    'laquo': 0x00AB,
    'not': 0x00AC,
    'shy': 0x00AD,
    'reg': 0x00AE,
    'macr': 0x00AF,
    'deg': 0x00B0,
    'plusmn': 0x00B1,
    'sup2': 0x00B2,
    'sup3': 0x00B3,
    'acute': 0x00B4,
    'micro': 0x00B5,
    'para': 0x00B6,
    'middot': 0x00B7,
    'cedil': 0x00B8,
    'sup1': 0x00B9,
    'ordm': 0x00BA,
    'raquo': 0x00BB,
    'frac14': 0x00BC,
    'frac12': 0x00BD,
    'frac34': 0x00BE,
    'iquest': 0x00BF,
    // ISO 8859-1 characters
    'Agrave': 0x00C0,
    'Aacute': 0x00C1,
    'Acirc': 0x00C2,
    'Atilde': 0x00C3,
    'Auml': 0x00C4,
    'Aring': 0x00C5,
    'AElig': 0x00C6,
    'Ccedil': 0x00C7,
    'Egrave': 0x00C8,
    'Eacute': 0x00C9,
    'Ecirc': 0x00CA,
    'Euml': 0x00CB,
    'Igrave': 0x00CC,
    'Iacute': 0x00CD,
    'Icirc': 0x00CE,
    'Iuml': 0x00CF,
    'ETH': 0x00D0,
    'Ntilde': 0x00D1,
    'Ograve': 0x00D2,
    'Oacute': 0x00D3,
    'Ocirc': 0x00D4,
    'Otilde': 0x00D5,
    'Ouml': 0x00D6,
    'times': 0x00D7,
    'Oslash': 0x00D8,
    'Ugrave': 0x00D9,
    'Uacute': 0x00DA,
    'Ucirc': 0x00DB,
    'Uuml': 0x00DC,
    'Yacute': 0x00DD,
    'THORN': 0x00DE,
    'szlig': 0x00DF,
    'agrave': 0x00E0,
    'aacute': 0x00E1,
    'acirc': 0x00E2,
    'atilde': 0x00E3,
    'auml': 0x00E4,
    'aring': 0x00E5,
    'aelig': 0x00E6,
    'ccedil': 0x00E7,
    'egrave': 0x00E8,
    'eacute': 0x00E9,
    'ecirc': 0x00EA,
    'euml': 0x00EB,
    'igrave': 0x00EC,
    'iacute': 0x00ED,
    'icirc': 0x00EE,
    'iuml': 0x00EF,
    'eth': 0x00F0,
    'ntilde': 0x00F1,
    'ograve': 0x00F2,
    'oacute': 0x00F3,
    'ocirc': 0x00F4,
    'otilde': 0x00F5,
    'ouml': 0x00F6,
    'divide': 0x00F7,
    'oslash': 0x00F8,
    'ugrave': 0x00F9,
    'uacute': 0x00FA,
    'ucirc': 0x00FB,
    'uuml': 0x00FC,
    'yacute': 0x00FD,
    'thorn': 0x00FE,
    'yuml': 0x00FF,
    // Math symbols (HTML4)
    'fnof': 0x0192,
    'Alpha': 0x0391,
    'Beta': 0x0392,
    'Gamma': 0x0393,
    'Delta': 0x0394,
    'Epsilon': 0x0395,
    'Zeta': 0x0396,
    'Eta': 0x0397,
    'Theta': 0x0398,
    'Iota': 0x0399,
    'Kappa': 0x039A,
    'Lambda': 0x039B,
    'Mu': 0x039C,
    'Nu': 0x039D,
    'Xi': 0x039E,
    'Omicron': 0x039F,
    'Pi': 0x03A0,
    'Rho': 0x03A1,
    'Sigma': 0x03A3,
    'Tau': 0x03A4,
    'Upsilon': 0x03A5,
    'Phi': 0x03A6,
    'Chi': 0x03A7,
    'Psi': 0x03A8,
    'Omega': 0x03A9,
    'alpha': 0x03B1,
    'beta': 0x03B2,
    'gamma': 0x03B3,
    'delta': 0x03B4,
    'epsilon': 0x03B5,
    'zeta': 0x03B6,
    'eta': 0x03B7,
    'theta': 0x03B8,
    'iota': 0x03B9,
    'kappa': 0x03BA,
    'lambda': 0x03BB,
    'mu': 0x03BC,
    'nu': 0x03BD,
    'xi': 0x03BE,
    'omicron': 0x03BF,
    'pi': 0x03C0,
    'rho': 0x03C1,
    'sigmaf': 0x03C2,
    'sigma': 0x03C3,
    'tau': 0x03C4,
    'upsilon': 0x03C5,
    'phi': 0x03C6,
    'chi': 0x03C7,
    'psi': 0x03C8,
    'omega': 0x03C9,
    'thetasym': 0x03D1,
    'upsih': 0x03D2,
    'piv': 0x03D6,
    // General punctuation
    'bull': 0x2022,
    'hellip': 0x2026,
    'prime': 0x2032,
    'Prime': 0x2033,
    'oline': 0x203E,
    'frasl': 0x2044,
    // Letterlike symbols
    'weierp': 0x2118,
    'image': 0x2111,
    'real': 0x211C,
    'trade': 0x2122,
    'alefsym': 0x2135,
    // Arrows
    'larr': 0x2190,
    'uarr': 0x2191,
    'rarr': 0x2192,
    'darr': 0x2193,
    'harr': 0x2194,
    'crarr': 0x21B5,
    'lArr': 0x21D0,
    'uArr': 0x21D1,
    'rArr': 0x21D2,
    'dArr': 0x21D3,
    'hArr': 0x21D4,
    // Mathematical operators
    'forall': 0x2200,
    'part': 0x2202,
    'exist': 0x2203,
    'empty': 0x2205,
    'nabla': 0x2207,
    'isin': 0x2208,
    'notin': 0x2209,
    'ni': 0x220B,
    'prod': 0x220F,
    'sum': 0x2211,
    'minus': 0x2212,
    'lowast': 0x2217,
    'radic': 0x221A,
    'prop': 0x221D,
    'infin': 0x221E,
    'ang': 0x2220,
    'and': 0x2227,
    'or': 0x2228,
    'cap': 0x2229,
    'cup': 0x222A,
    'int': 0x222B,
    'there4': 0x2234,
    'sim': 0x223C,
    'cong': 0x2245,
    'asymp': 0x2248,
    'ne': 0x2260,
    'equiv': 0x2261,
    'le': 0x2264,
    'ge': 0x2265,
    'sub': 0x2282,
    'sup': 0x2283,
    'nsub': 0x2284,
    'sube': 0x2286,
    'supe': 0x2287,
    'oplus': 0x2295,
    'otimes': 0x2297,
    'perp': 0x22A5,
    'sdot': 0x22C5,
    // Miscellaneous technical
    'lceil': 0x2308,
    'rceil': 0x2309,
    'lfloor': 0x230A,
    'rfloor': 0x230B,
    'lang': 0x2329,
    'rang': 0x232A,
    // Geometric shapes
    'loz': 0x25CA,
    // Miscellaneous symbols
    'spades': 0x2660,
    'clubs': 0x2663,
    'hearts': 0x2665,
    'diams': 0x2666,
    // Latin Extended-B
    'OElig': 0x0152,
    'oelig': 0x0153,
    'Scaron': 0x0160,
    'scaron': 0x0161,
    'Yuml': 0x0178,
    // Spacing Modifier Letters
    'circ': 0x02C6,
    'tilde': 0x02DC,
    // General Punctuation
    'ensp': 0x2000,
    'emsp': 0x2001,
    'thinsp': 0x2009,
    'zwnj': 0x200C,
    'zwj': 0x200D,
    'lrm': 0x200E,
    'rlm': 0x200F,
    'ndash': 0x2013,
    'mdash': 0x2014,
    'lsquo': 0x2018,
    'rsquo': 0x2019,
    'sbquo': 0x201A,
    'ldquo': 0x201C,
    'rdquo': 0x201D,
    'bdquo': 0x201E,
    'dagger': 0x2020,
    'Dagger': 0x2021,
    'permil': 0x2030,
    'lsaquo': 0x2039,
    'rsaquo': 0x203A,
    // XML predefined entities
    'lt': 0x003C,
    'gt': 0x003E,
    'amp': 0x0026,
    'apos': 0x0027,
    'quot': 0x0022,
  };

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

      // 对齐上游：`getChapter(index+1)?.url ?: getChapter(0)?.url`。
      // 下一章存在但 url 为空时上游返回空串（不跨章回退），
      // 否则 nextContentUrl 可能提前命中"下一章"把分页截断。
      if (nextChapter != null) {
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
    cleaned = cleaned.replaceAll(_htmlTagRegex, '');

    // 解码HTML实体（使用完整的HTML4实体解码）
    if (cleaned.contains('&')) {
      cleaned = _unescapeHtml(cleaned);
    }

    // 规范化换行
    cleaned = cleaned.replaceAll(_rnRegex, '\n');
    cleaned = cleaned.replaceAll(_multiNewlineRegex, '\n\n');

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

  /// 批量正文（对应上游 BookContent.analyzeContentBatch）
  ///
  /// 执行书源的 `contentBatch` 规则：规则内部拿到本批章节数组，每处理完
  /// 一章调用 `java.cacheContent(chapter, content)` 回存。
  ///
  /// 返回**书源没有回存的章节**，由调用方按普通单章流程重试
  /// （与上游一致，返回值是 missing 而不是成功列表）。
  static Future<List<BookChapter>> analyzeContentBatch({
    required BookSource bookSource,
    required Book book,
    required List<BookChapter> chapters,
  }) async {
    final contentBatch = bookSource.getContentRule().contentBatch;
    if (contentBatch == null || contentBatch.trim().isEmpty) {
      throw const NoStackTraceException('书源未配置批量正文规则');
    }
    if (chapters.isEmpty) return const <BookChapter>[];

    final context = BatchContentContext(
      chapters: chapters,
      onSave: (chapter, content) async {
        await BookHelp.saveContent(bookSource, book, chapter, content);
        return true;
      },
    );

    final analyzeRule = AnalyzeRule(source: bookSource);
    try {
    analyzeRule.setChapter(chapters.first);
    analyzeRule.setBatchContext(context);
    analyzeRule.setBaseUrl(
      book.tocUrl.isNotEmpty ? book.tocUrl : bookSource.bookSourceUrl,
    );

    Debug.log(
      sourceUrl: bookSource.bookSourceUrl,
      msg: '≡开始批量下载,本批${chapters.length}章',
    );

    try {
      final script = contentBatch.trim();
      final isJs = script.startsWith('<js>') || script.startsWith('@js:');
      final js = isJs
          ? script.replaceFirst(RegExp(r'^(<js>|@js:)', caseSensitive: false), '')
          : script;
      if (isJs || _looksLikeJs(script)) {
        await analyzeRule.evalJSAsync(js, result: chapters);
      } else {
        // 上游只允许 JS：非 JS 直接报错，避免误当成普通规则解析
        throw const NoStackTraceException('批量正文规则只能包含 JavaScript');
      }
    } finally {
      context.close();
    }

    final missing = context.missingChapters();
    Debug.log(
      sourceUrl: bookSource.bookSourceUrl,
      msg: '≡批量下载完成,成功${context.savedCount()}章,未回存${missing.length}章',
    );
    return missing;
    } finally {
      analyzeRule.dispose();
    }
  }

  /// 判断一段文本是否是 JS（`<js>` 之外的裸脚本：含 java./JSON./function/=> 等）
  static bool _looksLikeJs(String script) {
    final text = script.trim();
    if (text.isEmpty) return false;
    return text.contains('java.') ||
        text.startsWith('var ') ||
        text.startsWith('let ') ||
        text.startsWith('const ') ||
        text.contains('function') ||
        text.contains('=>');
  }
}
