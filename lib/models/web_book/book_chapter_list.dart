/// 章节列表解析 - 对应原 Android 项目的 model/webBook/BookChapterList.kt
///
/// 负责从书源规则解析章节列表
library;

import '../../data/entities/book.dart';
import '../../data/entities/book_chapter.dart';
import '../../data/entities/book_source.dart';
import '../../data/entities/replace_rule.dart'; // 添加 ReplaceRule
import '../analyze_rule/analyze_rule_tool.dart';
import '../../helpers/book/content_processor.dart'; // 添加 ContentProcessor
import '../../helpers/config/app_config.dart'; // 添加 AppConfig
import '../../utils/chinese_utils.dart'; // 添加 ChineseUtils
import '../debug.dart'; // 添加 Debug
import 'package:flutter_js/flutter_js.dart'; // 添加 JavascriptRuntime

/// 章节列表解析器
class BookChapterListParser {
  /// 解析章节列表
  static Future<List<BookChapter>> parseChapterList({
    required BookSource source,
    required Book book,
    required String baseUrl,
    required String redirectUrl,
    required String html,
    int startIndex = 0,
  }) async {
    try {
      if (html.isEmpty) {
        throw Exception('HTML内容为空');
      }

      var chapterList = <BookChapter>[];

      // 获取目录规则（对应原项目 Line 48）
      final tocRule = source.getTocRule();

      var listRule = tocRule.chapterList ?? '';
      var reverse = false;

      if (listRule.startsWith('-')) {
        reverse = true;
        listRule = listRule.substring(1);
      }
      if (listRule.startsWith('+')) {
        listRule = listRule.substring(1);
      }

      // 解析章节列表（对应原项目 Line 187-189）
      Debug.log(sourceUrl: source.bookSourceUrl, msg: '┌获取目录列表');
      final analyzeRule = AnalyzeRule(ruleData: book, source: source);
      analyzeRule.setContent(html);
      analyzeRule.setBaseUrl(baseUrl);
      analyzeRule.setRedirectUrl(redirectUrl);

      final elements = analyzeRule.getElements(listRule);
      Debug.log(
        sourceUrl: source.bookSourceUrl,
        msg: '└列表大小:${elements.length}',
      );

      if (elements.isEmpty) {
        throw Exception('章节列表为空');
      }

      // 分割规则（对应原项目 Line 211-216）
      final nameRules = analyzeRule.splitSourceRule(tocRule.chapterName ?? '');
      final urlRules = analyzeRule.splitSourceRule(tocRule.chapterUrl ?? '');
      final vipRules = analyzeRule.splitSourceRule(tocRule.isVip ?? '');
      final payRules = analyzeRule.splitSourceRule(tocRule.isPay ?? '');
      final updateTimeRules = analyzeRule.splitSourceRule(
        tocRule.updateTime ?? '',
      );
      final isVolumeRules = analyzeRule.splitSourceRule(tocRule.isVolume ?? '');

      Debug.log(sourceUrl: source.bookSourceUrl, msg: '┌解析目录列表');
      for (int index = 0; index < elements.length; index++) {
        final item = elements[index];

        analyzeRule.setContent(item);

        final bookChapter = BookChapter(
          bookUrl: book.bookUrl,
          baseUrl: redirectUrl,
        );

        // 设置章节数据（对应原项目 Line 221）
        analyzeRule.setChapter(bookChapter);

        // 获取章节标题（对应原项目 Line 222）
        bookChapter.title = analyzeRule.getStringFromRules(nameRules);

        // 获取章节URL（对应原项目 Line 223）
        bookChapter.url = analyzeRule.getStringFromRules(urlRules);

        // 获取更新时间（对应原项目 Line 224）
        bookChapter.tag = analyzeRule.getStringFromRules(updateTimeRules);

        // 判断是否为卷（对应原项目 Line 225-229）
        final isVolume = analyzeRule.getStringFromRules(isVolumeRules);
        bookChapter.isVolume = _isTrue(isVolume);

        // 如果URL为空，使用备用方案（对应原项目 Line 230-244）
        if (bookChapter.url.isEmpty) {
          if (bookChapter.isVolume) {
            bookChapter.url = '${bookChapter.title}$index';
            Debug.log(
              sourceUrl: source.bookSourceUrl,
              msg: '⇒一级目录$index未获取到url,使用标题替代',
            );
          } else {
            bookChapter.url = baseUrl;
            Debug.log(
              sourceUrl: source.bookSourceUrl,
              msg: '⇒目录$index未获取到url,使用baseUrl替代',
            );
          }
        }

        // 只有标题不为空才添加（对应原项目 Line 245-255）
        if (bookChapter.title.isNotEmpty) {
          final isVip = analyzeRule.getStringFromRules(vipRules);
          if (_isTrue(isVip)) {
            bookChapter.isVip = true;
          }

          final isPay = analyzeRule.getStringFromRules(payRules);
          if (_isTrue(isPay)) {
            bookChapter.isPay = true;
          }

          chapterList.add(bookChapter);
        }
      }

      Debug.log(sourceUrl: source.bookSourceUrl, msg: '└目录列表解析完成');

      if (chapterList.isEmpty) {
        Debug.log(sourceUrl: source.bookSourceUrl, msg: '◇章节列表为空');
      } else {
        Debug.log(sourceUrl: source.bookSourceUrl, msg: '≡首章信息');
        Debug.log(
          sourceUrl: source.bookSourceUrl,
          msg: '◇章节名称:${chapterList[0].title}',
        );
        Debug.log(
          sourceUrl: source.bookSourceUrl,
          msg: '◇章节链接:${chapterList[0].url}',
        );
        Debug.log(
          sourceUrl: source.bookSourceUrl,
          msg: '◇章节信息:${chapterList[0].tag}',
        );
        Debug.log(
          sourceUrl: source.bookSourceUrl,
          msg: '◇是否VIP:${chapterList[0].isVip}',
        );
        Debug.log(
          sourceUrl: source.bookSourceUrl,
          msg: '◇是否购买:${chapterList[0].isPay}',
        );
      }

      // 反转（如果需要）
      if (!reverse) {
        chapterList = chapterList.reversed.toList();
      }

      // 去重
      final seen = <String>{};
      var uniqueChapters = <BookChapter>[];
      for (final chapter in chapterList) {
        if (!seen.contains(chapter.url)) {
          seen.add(chapter.url);
          uniqueChapters.add(chapter);
        }
      }

      // 根据书籍配置决定是否再次反转（对应原项目 Line 126-128）
      if (!book.getReverseToc()) {
        uniqueChapters = uniqueChapters.reversed.toList();
      }

      // 设置章节序号（对应原项目 BookChapterList.kt Line 131-132）
      for (int i = 0; i < uniqueChapters.length; i++) {
        uniqueChapters[i].index = i;
      }

      Debug.log(sourceUrl: book.origin, msg: '◇目录总数:${uniqueChapters.length}');

      // 执行formatJs格式化章节标题（对应原项目 Line 134-152）
      final formatJs = tocRule.formatJs;
      if (formatJs != null && formatJs.isNotEmpty) {
        try {
          // 创建 JS 引擎（对应原项目 Line 136）
          final jsRuntime = getJavascriptRuntime(
            forceJavascriptCoreOnAndroid: false,
          );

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
              // 更新章节标题
              bookChapter.title = result.stringResult;
            }

            // 更新 gInt（如果 JS 代码修改了它）
            final gIntResult = jsRuntime.evaluate('gInt');
            gInt = int.tryParse(gIntResult.stringResult) ?? gInt;
          }
        } catch (e) {
          // 记录错误（对应原项目 Line 147-149）
          Debug.log(sourceUrl: book.origin, msg: '格式化标题出错, $e');
        }
      }

      // 应用标题替换规则（对应原项目 Line 153）
      final replaceRules = ContentProcessor.get(book).getTitleReplaceRules();

      // 更新书籍的最新章节信息（对应原项目 Line 154-166）
      // 1. 更新当前章节标题（对应原项目 Line 154-155）
      final durChapterIndex = book.durChapterIndex;
      if (uniqueChapters.isNotEmpty) {
        final durChapter = uniqueChapters.length > durChapterIndex
            ? uniqueChapters[durChapterIndex]
            : uniqueChapters.last;
        book.durChapterTitle = _getDisplayTitle(
          durChapter,
          replaceRules,
          book.getUseReplaceRule(),
        );
      }

      // 2. 更新总章节数和新章节计数（对应原项目 Line 156-159）
      if (book.totalChapterNum < uniqueChapters.length) {
        book.lastCheckCount = uniqueChapters.length - book.totalChapterNum;
        book.latestChapterTime = DateTime.now().millisecondsSinceEpoch;
      }

      // 3. 更新最后检查时间（对应原项目 Line 160）
      book.lastCheckTime = DateTime.now().millisecondsSinceEpoch;

      // 4. 更新总章节数（对应原项目 Line 161）
      book.totalChapterNum = uniqueChapters.length;

      // 5. 更新最新章节标题（对应原项目 Line 162-164）
      if (uniqueChapters.isNotEmpty) {
        // 模拟总章节数（如果没有则使用实际总数）
        final simulatedIndex = book.simulatedTotalChapterNum() - 1;
        final latestChapter =
            simulatedIndex >= 0 && simulatedIndex < uniqueChapters.length
            ? uniqueChapters[simulatedIndex]
            : uniqueChapters.last;
        book.latestChapterTitle = _getDisplayTitle(
          latestChapter,
          replaceRules,
          book.getUseReplaceRule(),
        );
      }

      return uniqueChapters;
    } catch (e) {
      throw Exception('解析章节列表失败: $e');
    }
  }

  /// 判断字符串是否为true
  static bool _isTrue(String? value) {
    if (value == null || value.isEmpty) return false;
    return value.toLowerCase() == 'true' || value == '1';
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

  /// 解析下一分页URL（对应原项目 Line 192-207）
  static List<String> parseNextPageUrls({
    required String html,
    required String? ruleNextTocUrl,
    required String redirectUrl,
    required AnalyzeRule analyzeRule,
  }) {
    final nextUrlList = <String>[];

    if (ruleNextTocUrl == null || ruleNextTocUrl.isEmpty) {
      return nextUrlList;
    }

    Debug.log(sourceUrl: '', msg: '┌获取目录下一页列表');

    // 使用 AnalyzeRule 获取下一页URL列表
    final nextUrls = analyzeRule.getStringList(ruleNextTocUrl, isUrl: true);

    if (nextUrls != null) {
      for (final url in nextUrls) {
        if (url != redirectUrl) {
          nextUrlList.add(url);
        }
      }
    }

    Debug.log(sourceUrl: '', msg: '└${nextUrlList.join(',\n')}');

    return nextUrlList;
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

  /// 获取显示标题（对应原项目 BookChapter.getDisplayTitle）
  ///
  /// [chapter] 章节对象
  /// [replaceRules] 替换规则列表
  /// [useReplace] 是否使用替换规则
  ///
  /// 返回：处理后的标题
  static String _getDisplayTitle(
    BookChapter chapter,
    List<ReplaceRule> replaceRules,
    bool useReplace,
  ) {
    var title = chapter.title;

    // 应用替换规则
    if (useReplace) {
      for (final rule in replaceRules) {
        if (rule.pattern.isEmpty) continue;

        try {
          if (rule.isRegex) {
            title = title.replaceAll(RegExp(rule.pattern), rule.replacement);
          } else {
            title = title.replaceAll(rule.pattern, rule.replacement);
          }
        } catch (e) {
          // 正则错误，跳过
          Debug.log(sourceUrl: '', msg: '标题替换规则出错: ${rule.name}, $e');
        }
      }
    }

    // 简繁转换
    final converterType = AppConfig.instance.chineseConverterType;
    if (converterType == 1) {
      // 繁体转简体
      title = ChineseUtils.t2s(title);
    } else if (converterType == 2) {
      // 简体转繁体
      title = ChineseUtils.s2t(title);
    }

    return title;
  }
}
