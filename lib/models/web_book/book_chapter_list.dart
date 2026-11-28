/// 章节列表解析 - 对应原 Android 项目的 model/webBook/BookChapterList.kt
///
/// 负责从书源规则解析章节列表
library;

import 'package:legava/generated/i18n_keys.dart';
import 'dart:async'; // unawaited

import '../../constants/app_pattern.dart';
import '../../data/entities/book.dart';
import '../../data/entities/book_chapter.dart';
import '../../data/entities/book_source.dart';
import '../../data/app_database.dart'; // appDb
import '../../exceptions/toc_empty_exception.dart'; // TocEmptyException
import '../analyze_rule/analyze_rule_tool.dart';
import '../analyze_rule/analyze_url.dart'; // AnalyzeUrl
import '../../helpers/book/content_processor.dart'; // 添加 ContentProcessor
import '../../helpers/config/app_config.dart'; // 添加 AppConfig
import '../debug.dart'; // 添加 Debug
import '../../utils/js_engine/js_engine_manager.dart'; // JsEngineManager.createRuntime
import 'package:semaphore/semaphore.dart'; // LocalSemaphore
import '../../utils/app_i18n.dart'; // AppI18n

/// 章节列表解析器
class BookChapterListParser {
  /// 解析章节列表（对应原项目 analyzeChapterList）
  static Future<List<BookChapter>> parseChapterList({
    required BookSource source,
    required Book book,
    required String baseUrl,
    required String redirectUrl,
    required String html,
    int startIndex = 0,
  }) async {
    if (html.isEmpty) {
      // 对齐上游：body 为空 → error_get_web_content（访问网站失败：<url>）
      throw Exception(
        I18nFmt.errorGetWebContent(baseUrl),
      );
    }

    var chapterList = <BookChapter>[];
    Debug.log(sourceUrl: source.bookSourceUrl, msg: '≡获取成功:$baseUrl');
    Debug.log(sourceUrl: source.bookSourceUrl, msg: html, state: 30);

    final tocRule = source.getTocRule();
    final nextUrlList = [redirectUrl];
    var reverse = false;
    var listRule = tocRule.chapterList ?? '';

    if (listRule.startsWith('-')) {
      reverse = true;
      listRule = listRule.substring(1);
    }
    if (listRule.startsWith('+')) {
      listRule = listRule.substring(1);
    }

    // 解析第一页（对应原项目 Line 59-63）
    var chapterData = await _analyzeChapterList(
      book: book,
      baseUrl: baseUrl,
      redirectUrl: redirectUrl,
      body: html,
      tocRule: tocRule,
      listRule: listRule,
      bookSource: source,
      log: true,
    );
    chapterList.addAll(chapterData.$1);

    // 处理目录分页（对应原项目 Line 65-115）
    switch (chapterData.$2.length) {
      case 0:
        // 无下一页
        break;
      case 1:
        // 单个下一页：循环请求直到无更多页（对应原项目 Line 67-87）
        var nextUrl = chapterData.$2[0];
        while (nextUrl.isNotEmpty && !nextUrlList.contains(nextUrl)) {
          nextUrlList.add(nextUrl);
          final analyzeUrl = AnalyzeUrl(
            mUrl: nextUrl,
            source: source,
            ruleData: book,
          );
          final res = await analyzeUrl.getStrResponseAwait();
          if (res.body != null && res.body!.isNotEmpty) {
            chapterData = await _analyzeChapterList(
              book: book,
              baseUrl: nextUrl,
              redirectUrl: nextUrl,
              body: res.body!,
              tocRule: tocRule,
              listRule: listRule,
              bookSource: source,
            );
            nextUrl = chapterData.$2.isNotEmpty ? chapterData.$2[0] : '';
            chapterList.addAll(chapterData.$1);
          } else {
            break;
          }
        }
        Debug.log(
          sourceUrl: source.bookSourceUrl,
          msg: '◇目录总页数:${nextUrlList.length}',
        );

      default:
        // 多个下一页：使用受控并发请求所有分页（对应原项目 Line 90-114）
        Debug.log(
          sourceUrl: source.bookSourceUrl,
          msg: '◇并发解析目录,总页数:${chapterData.$2.length}',
        );
        final threadCount = AppConfig.instance.threadCount;
        final semaphore = LocalSemaphore(threadCount);
        final futures = <Future<List<BookChapter>>>[];

        for (final urlStr in chapterData.$2) {
          await semaphore.acquire();
          futures.add(_fetchChapterPage(
            urlStr: urlStr,
            source: source,
            book: book,
            tocRule: tocRule,
            listRule: listRule,
            semaphore: semaphore,
          ));
        }

        final results = await Future.wait(futures);
        for (final pageChapters in results) {
          chapterList.addAll(pageChapters);
        }
    }

    if (chapterList.isEmpty) {
      throw TocEmptyException(AppI18n.t('chapter_list_empty'));
    }

    // 反转（对应原项目 Line 119-121）
    if (!reverse) {
      chapterList = chapterList.reversed.toList();
    }

    // 去重（对应原项目 Line 123-125 的 `LinkedHashSet(chapterList)`）
    //
    // 去重键必须是 **url 一个字段**：原项目 `BookChapter.equals` 是
    // `other.url == url`、`hashCode = url.hashCode()`
    //（`BookChapter.kt:87-94`），本端 `BookChapter.operator ==` 同样如此。
    // 早期这里用 `'${url}_${title}'`，与实体自身的相等性定义矛盾——
    // 同一个 url、标题不同的条目会被当成两条保留，章节数与序号都和原项目不同。
    //
    // ⚠️ 可见影响：章节 url 取不到时会回退成 baseUrl（见上方 L324），
    // 这类条目在原项目里会被折叠成一条；本端此前会全部保留。
    final seen = <String>{};
    var uniqueChapters = <BookChapter>[];
    for (final chapter in chapterList) {
      if (seen.add(chapter.url)) {
        uniqueChapters.add(chapter);
      }
    }

    // 根据书籍配置决定是否再次反转（对应原项目 Line 126-128）
    if (!book.getReverseToc()) {
      uniqueChapters = uniqueChapters.reversed.toList();
    }

    // 设置章节序号（对应原项目 Line 131-132）
    for (int i = 0; i < uniqueChapters.length; i++) {
      uniqueChapters[i].index = i;
    }

    Debug.log(sourceUrl: book.origin, msg: '◇目录总数:${uniqueChapters.length}');

    // 执行formatJs格式化章节标题（对应原项目 Line 134-152）
    final formatJs = tocRule.formatJs;
    if (formatJs != null && formatJs.isNotEmpty) {
      try {
        // 走 JsEngineManager.createRuntime()，确保与别处一致地具备
        // XMLHttpRequest + fetch 能力。
        final jsRuntime = JsEngineManager.createRuntime();

        var gInt = 0; // 全局计数器（对应原项目 Line 138）

        for (int index = 0; index < uniqueChapters.length; index++) {
          final bookChapter = uniqueChapters[index];

          // 设置变量绑定（对应原项目 Line 139-142）
          jsRuntime.evaluate('var index = ${index + 1};');
          jsRuntime.evaluate(
            'var title = "${_escapeJsString(bookChapter.title)}";',
          );
          jsRuntime.evaluate('var gInt = $gInt;');

          // 执行 formatJs（对应原项目 Line 143-146）
          final result = jsRuntime.evaluate(formatJs);

          if (result.stringResult.isNotEmpty) {
            bookChapter.title = result.stringResult;
          }

          // 更新 gInt（如果 JS 代码修改了它）
          final gIntResult = jsRuntime.evaluate('gInt');
          gInt = int.tryParse(gIntResult.stringResult) ?? gInt;
        }
      } catch (e) {
        Debug.log(sourceUrl: book.origin, msg: '格式化标题出错, $e');
      }
    }

    // 应用标题替换规则（对应原项目 Line 153）
    final replaceRules = (await ContentProcessor.getAsync(book)).getTitleReplaceRules();

    // 更新书籍的最新章节信息（对应原项目 Line 154-166）
    final durChapterIndex = book.durChapterIndex;
    if (uniqueChapters.isNotEmpty) {
      final durChapter = uniqueChapters.length > durChapterIndex
          ? uniqueChapters[durChapterIndex]
          : uniqueChapters.last;
      // 对应原项目 Line 154-158: chapter.getDisplayTitle(replaceRules, useReplace)
      //
      // 之前这里有一份本地副本 `_getDisplayTitle`，它的**处理顺序与原项目相反**
      //（先应用替换规则再做简繁转换，原项目是先简繁后替换），而且**漏了**
      // `title.replace(AppPattern.rnRegex, "")` 这步去换行——两份实现不一致。
      // 直接复用 BookChapter.getDisplayTitle，保证只有一份实现。
      book.durChapterTitle = durChapter.getDisplayTitle(
        replaceRules: replaceRules,
        useReplace: book.getUseReplaceRule(),
      );
    }

    if (book.totalChapterNum < uniqueChapters.length) {
      book.lastCheckCount = uniqueChapters.length - book.totalChapterNum;
      book.latestChapterTime = DateTime.now().millisecondsSinceEpoch;
    }

    book.lastCheckTime = DateTime.now().millisecondsSinceEpoch;
    book.totalChapterNum = uniqueChapters.length;

    if (uniqueChapters.isNotEmpty) {
      final simulatedIndex = book.simulatedTotalChapterNum() - 1;
      final latestChapter =
          simulatedIndex >= 0 && simulatedIndex < uniqueChapters.length
          ? uniqueChapters[simulatedIndex]
          : uniqueChapters.last;
      book.latestChapterTitle = latestChapter.getDisplayTitle(
        replaceRules: replaceRules,
        useReplace: book.getUseReplaceRule(),
      );
    }

    // 恢复字数信息（对应原项目 Line 166）
    _getWordCount(uniqueChapters, book);

    return uniqueChapters;
  }

  /// 解析单页章节列表（对应原项目 analyzeChapterList 私有方法）
  ///
  /// 返回 (章节列表, 下一页URL列表)
  static Future<(List<BookChapter>, List<String>)> _analyzeChapterList({
    required Book book,
    required String baseUrl,
    required String redirectUrl,
    required String body,
    required dynamic tocRule,
    required String listRule,
    required BookSource bookSource,
    bool getNextUrl = true,
    bool log = false,
  }) async {
    final analyzeRule = AnalyzeRule(ruleData: book, source: bookSource);
    try {
    analyzeRule.setContent(body);
    analyzeRule.setBaseUrl(baseUrl);
    analyzeRule.setRedirectUrl(redirectUrl);

    // 获取目录列表（对应原项目 Line 186-189）
    final chapterList = <BookChapter>[];
    Debug.log(sourceUrl: bookSource.bookSourceUrl, msg: '┌获取目录列表', print: log);
    final elements = await analyzeRule.getElementsAsync(listRule);
    Debug.log(sourceUrl: bookSource.bookSourceUrl, msg: '└列表大小:${elements.length}', print: log);

    // 获取下一页链接（对应原项目 Line 191-207）
    final nextUrlList = <String>[];
    final nextTocRule = tocRule.nextTocUrl;
    if (getNextUrl && nextTocRule != null && nextTocRule.isNotEmpty) {
      Debug.log(sourceUrl: bookSource.bookSourceUrl, msg: '┌获取目录下一页列表', print: log);
      final nextUrls = await analyzeRule.getStringListAsync(
        nextTocRule,
        isUrl: true,
      );
      if (nextUrls != null) {
        for (final item in nextUrls) {
          if (item != redirectUrl) {
            nextUrlList.add(item);
          }
        }
      }
      Debug.log(sourceUrl: bookSource.bookSourceUrl, msg: '└${nextUrlList.join("，\n")}', print: log);
    }

    if (elements.isNotEmpty) {
      Debug.log(sourceUrl: bookSource.bookSourceUrl, msg: '┌解析目录列表', print: log);
      final nameRule = analyzeRule.splitSourceRule(tocRule.chapterName ?? '');
      final urlRule = analyzeRule.splitSourceRule(tocRule.chapterUrl ?? '');
      final vipRule = analyzeRule.splitSourceRule(tocRule.isVip ?? '');
      final payRule = analyzeRule.splitSourceRule(tocRule.isPay ?? '');
      final upTimeRule = analyzeRule.splitSourceRule(tocRule.updateTime ?? '');
      final isVolumeRule = analyzeRule.splitSourceRule(tocRule.isVolume ?? '');

      for (int index = 0; index < elements.length; index++) {
        final item = elements[index];
        analyzeRule.setContent(item);

        final bookChapter = BookChapter(
          bookUrl: book.bookUrl,
          baseUrl: redirectUrl,
        );
        analyzeRule.setChapter(bookChapter);
        bookChapter.title = await analyzeRule.getStringFromRulesAsync(nameRule);
        // 章节链接必须走 isUrl：URL 规则多命中时拼接会得到多行废地址
        bookChapter.url = await analyzeRule.getStringFromRulesAsync(
          urlRule,
          isUrl: true,
        );

        // 章节信息（更新时间/字数混合），对齐上游 BookChapterList.kt:244-261
        final info = await analyzeRule.getStringFromRulesAsync(upTimeRule);
        final isVolume = await analyzeRule.getStringFromRulesAsync(isVolumeRule);
        bookChapter.isVolume = _isTrue(isVolume);
        if (bookChapter.isVolume) {
          bookChapter.tag = info;
        } else {
          // 从章节信息里识别「12.3万字」这类字数，剩余部分作为 tag
          final wordCountMatch = AppPattern.wordCountRegex.firstMatch(info);
          if (wordCountMatch != null) {
            bookChapter.wordCount = wordCountMatch.group(1)?.trim();
            bookChapter.tag = info.replaceFirst(wordCountMatch.group(0)!, '');
          } else {
            bookChapter.tag = info;
          }
        }

        if (bookChapter.url.isEmpty) {
          if (bookChapter.isVolume) {
            bookChapter.url = '${bookChapter.title}$index';
            Debug.log(
              sourceUrl: bookSource.bookSourceUrl,
              msg: '⇒一级目录$index未获取到url,使用标题替代',
            );
          } else {
            bookChapter.url = baseUrl;
            Debug.log(
              sourceUrl: bookSource.bookSourceUrl,
              msg: '⇒目录$index未获取到url,使用baseUrl替代',
            );
          }
        }

        if (bookChapter.title.isNotEmpty) {
          final isVip = await analyzeRule.getStringFromRulesAsync(vipRule);
          final isPay = await analyzeRule.getStringFromRulesAsync(payRule);
          if (_isTrue(isVip)) {
            bookChapter.isVip = true;
          }
          if (_isTrue(isPay)) {
            bookChapter.isPay = true;
          }
          chapterList.add(bookChapter);
        }
      }

      Debug.log(sourceUrl: bookSource.bookSourceUrl, msg: '└目录列表解析完成', print: log);
      if (chapterList.isEmpty) {
        Debug.log(sourceUrl: bookSource.bookSourceUrl, msg: '◇章节列表为空', print: log);
      } else {
        Debug.log(sourceUrl: bookSource.bookSourceUrl, msg: '≡首章信息', print: log);
        Debug.log(sourceUrl: bookSource.bookSourceUrl, msg: '◇章节名称:${chapterList[0].title}', print: log);
        Debug.log(sourceUrl: bookSource.bookSourceUrl, msg: '◇章节链接:${chapterList[0].url}', print: log);
        Debug.log(sourceUrl: bookSource.bookSourceUrl, msg: '◇章节信息:${chapterList[0].tag}', print: log);
        Debug.log(sourceUrl: bookSource.bookSourceUrl, msg: '◇是否VIP:${chapterList[0].isVip}', print: log);
        Debug.log(sourceUrl: bookSource.bookSourceUrl, msg: '◇是否购买:${chapterList[0].isPay}', print: log);
      }
    }

    return (chapterList, nextUrlList);
    } finally {
      analyzeRule.dispose();
    }
  }

  /// 受控并发获取分页章节（对应原项目 mapAsync(threadCount) 逻辑）
  static Future<List<BookChapter>> _fetchChapterPage({
    required String urlStr,
    required BookSource source,
    required Book book,
    required dynamic tocRule,
    required String listRule,
    required LocalSemaphore semaphore,
  }) async {
    try {
      final analyzeUrl = AnalyzeUrl(
        mUrl: urlStr,
        source: source,
        ruleData: book,
      );
      final res = await analyzeUrl.getStrResponseAwait();
      final body = res.body ?? '';
      if (body.isEmpty) return [];

      final chapterData = await _analyzeChapterList(
        book: book,
        baseUrl: urlStr,
        redirectUrl: res.url,
        body: body,
        tocRule: tocRule,
        listRule: listRule,
        bookSource: source,
        getNextUrl: false,
      );
      return chapterData.$1;
    } finally {
      semaphore.release();
    }
  }

  /// 恢复字数信息（对应原项目 getWordCount Line 272-286）
  ///
  /// 从数据库中已有的章节记录恢复字数
  static void _getWordCount(List<BookChapter> list, Book book) {
    if (!AppConfig.instance.tocCountWords) {
      return;
    }
    // 异步获取数据库中的章节列表，然后恢复字数（发起后不管）
    unawaited(_getWordCountAsync(list, book));
  }

  /// 异步恢复字数信息
  static Future<void> _getWordCountAsync(List<BookChapter> list, Book book) async {
    try {
      final chapterList = await appDb.bookChapterDao.getChapterList(book.bookUrl);
      if (chapterList.isNotEmpty) {
        final map = <String, String?>{};
        for (final chapter in chapterList) {
          map[chapter.getFileName()] = chapter.wordCount;
        }
        for (final bookChapter in list) {
          final wordCount = map[bookChapter.getFileName()];
          if (wordCount != null) {
            bookChapter.wordCount = wordCount;
          }
        }
      }
    } catch (e) {
      Debug.log(sourceUrl: book.origin, msg: '恢复字数信息失败: $e');
    }
  }

  /// 判断字符串是否为 true
  ///
  /// 对齐上游 `StringExtensions.isTrue()`：
  /// 非空且不匹配 `^(?i)(false|no|not|0|0.0)$` 即为 true。
  /// 分卷/VIP 规则常返回「是」「VIP」「正文」这类值，只认 "true"/"1"
  /// 会让分卷与 VIP 标记全部丢失。
  static final RegExp _falsePattern = RegExp(
    r'^(false|no|not|0|0\.0)$',
    caseSensitive: false,
  );

  static bool _isTrue(String? value) {
    if (value == null) return false;
    final text = value.trim();
    if (text.isEmpty || text.toLowerCase() == 'null') return false;
    return !_falsePattern.hasMatch(text);
  }

  /// 转义 JavaScript 字符串
  static String _escapeJsString(String str) {
    return str
        .replaceAll('\\', '\\\\')
        .replaceAll("'", "\\'")
        .replaceAll('"', '\\"')
        .replaceAll('\n', '\\n')
        .replaceAll('\r', '\\r')
        .replaceAll('\t', '\\t');
  }

  /// 合并章节列表
  static List<BookChapter> mergeChapters(
    List<BookChapter> existing,
    List<BookChapter> newChapters,
  ) {
    final merged = List<BookChapter>.from(existing);
    final existingUrls = existing.map((c) => c.url).toSet();

    for (final chapter in newChapters) {
      if (!existingUrls.contains(chapter.url)) {
        merged.add(chapter);
      }
    }

    return merged;
  }

  /// 排序章节列表
  static List<BookChapter> sortChapters(List<BookChapter> chapters) {
    return List.from(chapters)..sort((a, b) => a.index.compareTo(b.index));
  }

  /// 查找章节
  static BookChapter? findChapter(List<BookChapter> chapters, String keyword) {
    try {
      return chapters.firstWhere((chapter) => chapter.title.contains(keyword));
    } catch (e) {
      return null;
    }
  }

  /// 获取章节索引
  static int getChapterIndex(List<BookChapter> chapters, String chapterUrl) {
    return chapters.indexWhere((c) => c.url == chapterUrl);
  }

}
