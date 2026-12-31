/// EPUB文件解析器 - 对应原 Android 项目的 model/localBook/EpubFile.kt
///
/// 负责解析EPUB格式电子书，支持目录、章节内容和图片提取
/// 支持 startFragmentId/endFragmentId 精确定位章节内容
library;

import '../../utils/app_paths.dart';

import 'package:legava/generated/i18n_keys.dart';

import 'dart:collection';
import 'dart:io';
import 'dart:async';

import 'package:epub_core/epub_core.dart';
import 'package:legava/constants/app_log.dart';
import 'package:legava/utils/app_i18n.dart'; // AppI18n
import 'package:html/parser.dart' as html_parser;
import 'package:html/dom.dart' as dom;
import 'package:image/image.dart' as img; // 图片处理库
// 路径提供者

import '../../data/entities/book.dart';
import '../../data/entities/book_chapter.dart';
import 'base_local_book_parse.dart';
import '../../utils/md5_utils.dart';
import '../../utils/string_extensions.dart'; // encodeURI（hutool URLEncodeUtil）
import '../../utils/url_encoder.dart'; // UrlEncoder（java.net.URLDecoder 语义）
import '../../helpers/html_formatter.dart';

/// EPUB文件解析器
class EpubFile implements BaseLocalBookParse {
  Book _book;

  // 单例模式
  static EpubFile? _instance;

  // EPUB书籍对象：fromBytes 只解析容器/OPF/导航，不预解码全部正文/图片/字体
  EpubBook? _epubBook;

  // 读取 Completer，防止并发重复读取
  Completer<EpubBook?>? _readCompleter;

  // 已解压的 XHTML 文本缓存：避免每次翻章都从 Zip 重新解出全部前置章节。
  // 原实现无上限，大部头连续翻章会持续增长；这里按条目数与字符数双重限制。
  final LinkedHashMap<String, String> _htmlTextCache = LinkedHashMap();
  int _htmlTextChars = 0;
  static const int _maxHtmlTextEntries = 32;
  static const int _maxHtmlTextChars = 8 * 1024 * 1024;

  // 成品正文缓存（最多 8 章）：预取/回翻不再重复 DOM 解析与正则格式化
  final LinkedHashMap<String, String> _contentCache = LinkedHashMap();

  // 图片字节缓存（最多 32 张）：避免同一张图反复从 Zip 拷贝
  final LinkedHashMap<String, List<int>> _imageCache = LinkedHashMap();

  // 是否已初始化封面
  bool _coverInitialized = false;

  EpubFile._(this._book);

  /// 获取或创建EpubFile实例（单例）
  static EpubFile _getEFile(Book book) {
    if (_instance == null || _instance!._book.bookUrl != book.bookUrl) {
      _instance = EpubFile._(book);
      return _instance!;
    }
    _instance!._book = book;
    return _instance!;
  }

  /// 获取章节列表
  static Future<List<BookChapter>> parseChapterList(Book book) async {
    return await _getEFile(book)._getChapterList();
  }

  /// 获取章节内容
  static Future<String?> parseContent(Book book, BookChapter chapter) async {
    return await _getEFile(book)._getContent(chapter);
  }

  /// 获取图片
  static Future<List<int>?> parseImage(Book book, String href) async {
    return await _getEFile(book)._getImage(href);
  }

  /// 更新书籍信息
  static Future<void> parseUpBookInfo(Book book) async {
    await _getEFile(book)._upBookInfo();
  }

  /// 清除缓存
  static void clear() {
    _instance = null;
  }

  @override
  Future<void> upBookInfo(Book book) async {
    await _upBookInfo();
  }

  @override
  Future<List<BookChapter>> getChapterList(Book book) async {
    return await parseChapterList(book);
  }

  @override
  Future<String?> getContent(Book book, BookChapter chapter) async {
    return await parseContent(book, chapter);
  }

  @override
  Future<List<int>?> getImage(Book book, String href) async {
    return await parseImage(book, href);
  }

  /// 内部方法：读取EPUB文件
  ///
  /// EpubBook.fromBytes 只建 ZIP 目录并解析容器/OPF/导航，正文与图片按需读取；
  /// 不会像旧版 readBook 那样一次把整本书解码进内存导致 OOM。
  Future<EpubBook?> _readEpub() async {
    try {
      final file = File(_book.bookUrl);
      if (!await file.exists()) {
        throw Exception(I18nFmt.fileNotExists(_book.bookUrl));
      }

      final bytes = await file.readAsBytes();
      return EpubBook.fromBytes(bytes);
    } catch (e) {
      AppLog().put('读取Epub文件失败', error: e);
      return null;
    }
  }

  /// 内部方法：获取EPUB书籍对象（懒加载，使用 Completer 防止并发重复读取）
  Future<EpubBook?> _getEpubBook() async {
    if (_epubBook != null) return _epubBook;
    if (_readCompleter != null) return _readCompleter!.future;

    _readCompleter = Completer<EpubBook?>();
    try {
      _epubBook = await _readEpub();
      _readCompleter!.complete(_epubBook);
    } catch (e) {
      _readCompleter!.completeError(e);
      _readCompleter = null;
      rethrow;
    }
    return _epubBook;
  }

  /// 读取并缓存单个 XHTML 文本，loader 用方法引用避免依赖隐蔽的内部类型。
  Future<String> _readHtmlText(
    String href,
    Future<String> Function() loader,
  ) async {
    final cached = _htmlTextCache[href];
    if (cached != null) {
      // LinkedHashMap 更新不会移动顺序，先删后插以维持 LRU 语义。
      _htmlTextCache.remove(href);
      _htmlTextCache[href] = cached;
      return cached;
    }
    final text = await loader();
    _htmlTextCache[href] = text;
    _htmlTextChars += text.length;
    while (_htmlTextCache.length > _maxHtmlTextEntries ||
        _htmlTextChars > _maxHtmlTextChars) {
      final oldest = _htmlTextCache.keys.first;
      final removed = _htmlTextCache.remove(oldest);
      if (removed != null) _htmlTextChars -= removed.length;
    }
    return text;
  }

  /// 只取当前章到下一章之间的资源；chapter href 顺序异常时退回全量遍历。
  Iterable<String> _sliceHtmlHrefs(
    List<String> orderedHrefs,
    String currentHref,
    String nextHref,
  ) {
    final currentIndex = orderedHrefs.indexOf(currentHref);
    if (currentIndex < 0) return orderedHrefs;
    final nextIndex = orderedHrefs.indexOf(nextHref);
    final endIndex = nextIndex > currentIndex
        ? nextIndex
        : orderedHrefs.length - 1;
    return orderedHrefs.sublist(currentIndex, endIndex + 1);
  }

  /// 读取单个 XHTML 文本（走 LRU 缓存）
  Future<String> _readHtmlFrom(EpubBook book, String href) =>
      _readHtmlText(href, () async => book.readString(href) ?? '');

  static String _baseHref(String href) => href.split('#').first;

  /// 从 URI 中取出锚点并解码一次（epub_core 保留百分号编码的 fragment）
  static String? _fragmentOf(String href) {
    if (!href.contains('#')) return null;
    final raw = EpubPath.fragment(href);
    if (raw == null || raw.isEmpty) return null;
    try {
      return UrlEncoder.javaUrlDecode(raw);
    } catch (_) {
      return raw;
    }
  }

  /// 内部方法：获取章节列表（对应原项目 EpubFile.getChapterList Line 310-356）
  Future<List<BookChapter>> _getChapterList() async {
    try {
      final epubBook = await _getEpubBook();
      if (epubBook == null) {
        return [];
      }

      final chapters = <BookChapter>[];

      // 从TOC（目录）中获取章节
      final tocChapters = epubBook.readingNavigation.toc;
      if (tocChapters.isNotEmpty) {
        // 对应原项目 parseFirstPage + parseMenu
        await _parseFirstPage(epubBook, chapters, tocChapters);
        _parseMenu(tocChapters, chapters);
        // 设置章节索引（对应原项目 Line 350-352）
        for (int i = 0; i < chapters.length; i++) {
          chapters[i].index = i;
        }
      } else if (_orderedHtmlHrefs(epubBook).isNotEmpty) {
        // 如果没有TOC，从HTML文件中提取（对应原项目 spineReferences 逻辑）
        await _parseChaptersFromHtml(epubBook, chapters);
      }

      // 设置书籍URL和生成唯一URL
      for (int i = 0; i < chapters.length; i++) {
        chapters[i].bookUrl = _book.bookUrl;
      }

      return chapters;
    } catch (e) {
      return [];
    }
  }

  /// 按 spine 顺序排好 HTML 资源 URI，再补上未在 spine 中出现的 HTML 资源。
  ///
  /// epub_core 已把 manifest/spine 的 href 统一解析为相对压缩包根的 URI，
  /// 因此这里直接取 `spine[].item.href` 即可，无需再做 idRef→href 映射。
  /// 与 spine 顺序一致很关键：无 NCX 目录的 epub 由 spine 决定章节顺序。
  List<String> _orderedHtmlHrefs(EpubBook epubBook) {
    final ordered = <String>[];
    final seen = <String>{};
    for (final entry in epubBook.spine) {
      final href = entry.item.href;
      if (entry.item.isHtmlContentDocument && seen.add(href)) {
        ordered.add(href);
      }
    }
    for (final item in epubBook.manifest) {
      if (item.isHtmlContentDocument && seen.add(item.href)) {
        ordered.add(item.href);
      }
    }
    return ordered;
  }

  /// 获取书籍起始页内容（对应原项目 parseFirstPage Line 361-407）
  ///
  /// 部分书籍第一章之前存在封面、引言、扉页等内容
  Future<void> _parseFirstPage(
    EpubBook epubBook,
    List<BookChapter> chapters,
    List<EpubNavItem> tocChapters,
  ) async {
    final orderedHrefs = _orderedHtmlHrefs(epubBook);
    if (orderedHrefs.isEmpty || tocChapters.isEmpty) return;

    // 找到第一个有资源的TOC章节
    final firstTocChapter = tocChapters.firstWhere(
      (ch) => ch.href != null,
      orElse: () => tocChapters.first,
    );

    // 获取第一个TOC章节的href（不含fragment）
    final firstRefHref = _baseHref(firstTocChapter.href ?? '');

    // 遍历HTML文件，找到第一个TOC章节之前的文件
    for (final href in orderedHrefs) {
      // 检查是否到达第一章
      if (_baseHref(href) == firstRefHref) break;

      String content;
      try {
        content = await _readHtmlFrom(epubBook, href);
      } catch (_) {
        continue;
      }
      if (content.isEmpty) continue;

      final chapter = BookChapter();
      chapter.bookUrl = _book.bookUrl;

      // 尝试从HTML中获取标题
      String? title;
      try {
        final doc = html_parser.parse(content);
        final titleElements = doc.getElementsByTagName('title');
        if (titleElements.isNotEmpty &&
            titleElements.first.text.trim().isNotEmpty) {
          title = titleElements.first.text.trim();
        }
      } catch (e) {
        // 忽略解析错误
      }

      chapter.title = title?.isNotEmpty == true
          ? title!
          : AppI18n.t('volume_start');
      chapter.url = _baseHref(href);
      chapter.startFragmentId = _fragmentOf(href);

      // 设置上一章的 endFragmentId 和 nextUrl（对应原项目 Line 401-402）
      chapters.lastOrNull?.endFragmentId = chapter.startFragmentId;
      chapters.lastOrNull?.putVariable('nextUrl', chapter.url);

      chapters.add(chapter);
    }
  }

  /// 从TOC解析章节（对应原项目 parseMenu Line 409-431）
  void _parseMenu(
    List<EpubNavItem> tocChapters,
    List<BookChapter> chapters,
  ) {
    for (final tocChapter in tocChapters) {
      final href = tocChapter.href;
      if (href != null) {
        final chapter = BookChapter();
        chapter.bookUrl = _book.bookUrl;
        chapter.title = tocChapter.title.isNotEmpty
            ? tocChapter.title
            : AppI18n.t('unknown_chapter');
        chapter.url = _baseHref(href);

        // 设置 startFragmentId（对应原项目 ref.fragmentId）
        // epub_core 的导航 href 把 fragment 拼在 URI 中（百分号编码），需解码一次
        chapter.startFragmentId = _fragmentOf(href);

        // 设置上一章的 endFragmentId 和 nextUrl（对应原项目 Line 421-422）
        chapters.lastOrNull?.endFragmentId = chapter.startFragmentId;
        chapters.lastOrNull?.putVariable('nextUrl', chapter.url);

        chapters.add(chapter);
      }

      // 递归处理子章节
      if (tocChapter.children.isNotEmpty) {
        // 上一章标记为卷名（对应原项目 Line 427）
        chapters.lastOrNull?.isVolume = true;
        _parseMenu(tocChapter.children, chapters);
      }
    }
  }

  /// 从HTML文件解析章节（对应原项目 spineReferences 逻辑 Line 317-346）
  ///
  /// **遍历顺序必须是 spine**（原项目 `eBook.spine.spineReferences`）。
  /// 本端早期直接遍历 `content.html` 这个 Map，那是 manifest/插入顺序，
  /// 与 spine 顺序不一定相同——无 NCX 目录的 epub 会因此章节顺序错乱。
  Future<void> _parseChaptersFromHtml(
    EpubBook epubBook,
    List<BookChapter> chapters,
  ) async {
    final ordered = _orderedHtmlHrefs(epubBook);

    int index = 0;
    for (final href in ordered) {
      String? content;
      try {
        content = await _readHtmlFrom(epubBook, href);
      } catch (_) {
        content = null;
      }

      // 尝试获取标题
      String? title;
      if (content != null && content.isNotEmpty) {
        try {
          final doc = html_parser.parse(content);
          final titleElements = doc.getElementsByTagName('title');
          if (titleElements.isNotEmpty) {
            title = titleElements.first.text.trim();
          }
        } catch (e) {
          // 忽略解析错误
        }
      }

      final chapter = BookChapter();
      chapter.index = index;
      chapter.bookUrl = _book.bookUrl;
      chapter.url = href;

      if (index == 0 && (title == null || title.isEmpty)) {
        chapter.title = AppI18n.t('img_cover');
      } else {
        chapter.title = title?.isNotEmpty == true
            ? title!
            : I18nFmt.chapterIndexN(index + 1);
      }

      // 设置上一章的 nextUrl（对应原项目 Line 343）
      chapters.lastOrNull?.putVariable('nextUrl', chapter.url);

      chapters.add(chapter);
      index++;
    }
  }

  /// 内部方法：获取章节内容（对应原项目 EpubFile.getContent Line 123-180）
  ///
  /// 支持 startFragmentId/endFragmentId 精确定位章节内容，
  /// 处理跨资源的章节内容
  Future<String?> _getContent(BookChapter chapter) async {
    try {
      // 删除标签的偏好会影响正文，作为缓存键的一部分
      final cacheKey =
          '${chapter.url}|${chapter.startFragmentId}|'
          '${chapter.endFragmentId}|${_book.getDelTag(Book.hTag)}|'
          '${_book.getDelTag(Book.rubyTag)}';
      final cachedContent = _contentCache[cacheKey];
      if (cachedContent != null) return cachedContent;

      final epubBook = await _getEpubBook();
      if (epubBook == null) {
        return null;
      }

      final nextChapterFirstResourceHref = _baseHref(
        chapter.getVariable('nextUrl'),
      );
      final currentChapterFirstResourceHref = _baseHref(chapter.url);
      final isLastChapter = nextChapterFirstResourceHref.isEmpty;
      final startFragmentId = chapter.startFragmentId;
      final endFragmentId = chapter.endFragmentId;
      final elements = <dom.Element>[];
      var findChapterFirstSource = false;
      final includeNextChapterResource =
          endFragmentId != null && endFragmentId.isNotEmpty;

      // 只解压当前章到下一章之间的资源，避免每翻一章都重解前面全部章节
      // 对应原项目 Line 136-159
      final orderedHrefs = _orderedHtmlHrefs(epubBook);
      final slicedHrefs = _sliceHtmlHrefs(
        orderedHrefs,
        currentChapterFirstResourceHref,
        nextChapterFirstResourceHref,
      );
      for (final href in slicedHrefs) {
        String content;
        try {
          content = await _readHtmlFrom(epubBook, href);
        } catch (_) {
          continue;
        }
        if (content.isEmpty) continue;

        if (!findChapterFirstSource) {
          if (currentChapterFirstResourceHref != href) continue;
          findChapterFirstSource = true;
          // 第一个xhtml文件（对应原项目 Line 141-143）
          elements.add(_getBody(content, href, startFragmentId, endFragmentId));
          // 不是最后章节 且 已经遍历到下一章节的内容时停止
          if (!isLastChapter && href == nextChapterFirstResourceHref) break;
          continue;
        }
        if (nextChapterFirstResourceHref != href) {
          // 其余部分（对应原项目 Line 149-150）
          elements.add(_getBody(content, href, null, null));
        } else {
          // 下一章节的第一个xhtml（对应原项目 Line 152-157）
          if (includeNextChapterResource) {
            // 有Fragment 则添加到上一章节
            elements.add(_getBody(content, href, null, endFragmentId));
          }
          break;
        }
      }

      // 清理不需要的元素（对应原项目 Line 161-177）
      for (final element in elements) {
        // title标签中的内容不需要显示在正文中，去除（对应原项目 Line 161）
        element.querySelectorAll('title').forEach((e) => e.remove());
        // 去除隐藏元素（对应原项目 Line 162）
        // html 包的 querySelectorAll 不支持 *= 子串属性选择器，改为按 style 属性过滤
        element
            .querySelectorAll('[style]')
            .where((e) {
              final style = e.attributes['style'] ?? '';
              return style.toLowerCase().contains('display:none');
            })
            .toList()
            .forEach((e) => e.remove());
        // img[src="cover.jpeg"] 去重（对应原项目 Line 163-165）
        final coverImgs = element.querySelectorAll('img[src="cover.jpeg"]');
        for (int i = 1; i < coverImgs.length; i++) {
          coverImgs[i].remove();
        }
        // 处理img标签（对应原项目 Line 166-173）
        element.querySelectorAll('img').forEach((imgElement) {
          if (imgElement.attributes.length <= 1) return;
          final src = imgElement.attributes['src'];
          imgElement.attributes.clear();
          if (src != null) {
            imgElement.attributes['src'] = src;
          }
        });
      }

      // ruby标签处理（对应原项目 Line 174-176）
      // 根据book.getDelTag(Book.rubyTag)决定是否删除rp, rt标签（注音标签）
      if (_book.getDelTag(Book.rubyTag)) {
        for (final element in elements) {
          element.querySelectorAll('rp').forEach((e) => e.remove());
          element.querySelectorAll('rt').forEach((e) => e.remove());
        }
      }

      // 拼接HTML并格式化（对应原项目 Line 178-179）
      final html = elements.map((e) => e.outerHtml).join();
      final result = HtmlFormatter.formatKeepImg(html);
      if (_contentCache.length >= 8) {
        _contentCache.remove(_contentCache.keys.first);
      }
      _contentCache[cacheKey] = result;
      return result;
    } catch (e) {
      return null;
    }
  }

  /// 解析HTML资源并根据fragmentId截取内容（对应原项目 EpubFile.getBody Line 182-250）
  ///
  /// [htmlContent] HTML内容字符串
  /// [href] 资源路径
  /// [startFragmentId] 起始fragment ID
  /// [endFragmentId] 结束fragment ID
  dom.Element _getBody(
    String htmlContent,
    String href,
    String? startFragmentId,
    String? endFragmentId,
  ) {
    // 封面页处理（对应原项目 Line 188-192）
    if (href.contains('titlepage.xhtml') || href.contains('cover')) {
      final doc = html_parser.parse('<body><img src="cover.jpeg" /></body>');
      return doc.body!;
    }

    // 解析HTML
    var bodyElement = html_parser.parse(htmlContent).body!;
    // 移除script和style标签
    bodyElement.querySelectorAll('script').forEach((e) => e.remove());
    bodyElement.querySelectorAll('style').forEach((e) => e.remove());

    // 获取body的HTML字符串
    var bodyString = bodyElement.outerHtml;
    final originBodyString = bodyString;

    // 根据startFragmentId截取（对应原项目 Line 215-219）
    if (startFragmentId != null && startFragmentId.isNotEmpty) {
      final startElement = _getElementById(bodyElement, startFragmentId);
      if (startElement != null) {
        final tagStart = startElement.outerHtml.split('\n').first;
        final tagStartIndex = bodyString.indexOf(tagStart);
        if (tagStartIndex >= 0) {
          bodyString =
              tagStart + bodyString.substring(tagStartIndex + tagStart.length);
        }
      }
    }

    // 根据endFragmentId截取（对应原项目 Line 221-225）
    if (endFragmentId != null &&
        endFragmentId.isNotEmpty &&
        endFragmentId != startFragmentId) {
      final endElement = _getElementById(bodyElement, endFragmentId);
      if (endElement != null) {
        final tagStart = endElement.outerHtml.split('\n').first;
        final tagStartIndex = bodyString.indexOf(tagStart);
        if (tagStartIndex >= 0) {
          bodyString = bodyString.substring(0, tagStartIndex);
        }
      }
    }

    // 如果截取过，重新解析（对应原项目 Line 228-229）
    if (bodyString != originBodyString) {
      bodyElement = html_parser.parse(bodyString).body!;
    }

    // H标签处理（对应原项目 Line 232-238）
    // 根据book.getDelTag(Book.hTag)决定是否删除h1-h6标签
    if (_book.getDelTag(Book.hTag)) {
      bodyElement
          .querySelectorAll('h1, h2, h3, h4, h5, h6')
          .forEach((e) => e.remove());
    }

    // 处理image标签（对应原项目 Line 239-248）
    bodyElement.querySelectorAll('image').forEach((imgElement) {
      imgElement.replaceWith(
        dom.Element.tag('img')
          ..attributes['src'] = imgElement.attributes['xlink:href'] ?? '',
      );
    });

    // 处理img标签的相对路径
    bodyElement.querySelectorAll('img').forEach((imgElement) {
      final src = imgElement.attributes['src']?.trim();
      if (src != null && src.isNotEmpty) {
        try {
          // 对应原项目 EpubFile.kt:244-246:
          //   val src = it.attr("src").trim().encodeURI()
          //   val href = res.href.encodeURI()
          //   val resolvedHref = URLDecoder.decode(URI(href).resolve(src).toString(), "UTF-8")
          // 两侧的 encodeURI 是 hutool 的 URLEncodeUtil.encodeQuery，不能省——
          // 资源路径里的中文、空格要先百分号编码才能交给 URI 解析。
          final encodedSrc = src.encodeURI();
          final encodedHref = href.encodeURI();
          final resolvedSrc = Uri.parse(encodedHref)
              .resolve(encodedSrc)
              .toString();
          // 对应原项目 EpubFile.kt:246 URLDecoder.decode(..., "UTF-8")
          // 是 java.net.URLDecoder，会把 '+' 解成空格；Uri.decodeComponent 不认 '+'
          imgElement.attributes['src'] = UrlEncoder.javaUrlDecode(resolvedSrc);
        } catch (e) {
          // URL解析失败，保持原样
        }
      }
    });

    return bodyElement;
  }

  /// 内部方法：获取图片
  Future<List<int>?> _getImage(String href) async {
    try {
      final epubBook = await _getEpubBook();
      if (epubBook == null) {
        return null;
      }

      // 解码URL（对应原项目 EpubFile.kt:254 URLDecoder.decode(href, "UTF-8")）
      final decodedHref = UrlEncoder.javaUrlDecode(href);
      final cached = _imageCache[decodedHref];
      if (cached != null) return cached;

      // 正文里的 src 已解码成压缩包内路径；manifest 的 href 是 URI 编码形式，
      // 这里按解码后的路径匹配清单项，再交给 epub_core 按需读字节。
      String? imageHref;
      for (final item in epubBook.manifest) {
        if (!item.isImage) continue;
        final archivePath = EpubPath.archivePath(item.href);
        if (item.href == href ||
            item.href == decodedHref ||
            archivePath == decodedHref ||
            archivePath?.toLowerCase() == decodedHref.toLowerCase()) {
          imageHref = item.href;
          break;
        }
      }
      // href 本身已可直接定位（如未列入 manifest 的图片资源）
      imageHref ??= href;

      final bytes = epubBook.readBytes(imageHref);
      if (bytes == null) {
        return null;
      }
      if (_imageCache.length >= 32) {
        _imageCache.remove(_imageCache.keys.first);
      }
      _imageCache[decodedHref] = bytes;
      return bytes;
    } catch (e) {
      return null;
    }
  }

  /// 内部方法：更新书籍信息
  Future<void> _upBookInfo() async {
    try {
      final epubBook = await _getEpubBook();
      if (epubBook == null) {
        // 对应原项目 eFile = null; book.intro = "书籍导入异常"
        EpubFile._instance = null;
        _book.intro = AppI18n.t('book_import_error');
        return;
      }

      // 更新封面
      unawaited(_upBookCover(false));

      // 更新书名（对应原项目 book.name = metadata.firstTitle）
      final metadata = epubBook.metadata;
      _book.name = metadata.title;

      // 书名为空时使用 originName 作为备选（对应原项目 Line 291）
      if (_book.name.isEmpty) {
        _book.name = _book.originName.replaceAll('.epub', '');
      }

      // 更新作者（对应原项目 Line 294-297）
      final authors = metadata.creators;
      if (authors.isNotEmpty) {
        _book.author = authors.first.name.replaceAll(
          RegExp(r'^, |, $'),
          '',
        );
      }

      // 更新简介（对应原项目 Line 299-306）
      final description = metadata.description;
      if (description != null && description.isNotEmpty) {
        // 检查是否为XML格式（对应原项目 desc.isXml()）
        if (description.contains('<') && description.contains('>')) {
          try {
            final doc = html_parser.parse(description);
            _book.intro = doc.body?.text ?? description;
          } catch (e) {
            _book.intro = description;
          }
        } else {
          _book.intro = description;
        }
      }
    } catch (e) {
      // 更新书籍信息失败
    }
  }

  /// 更新书籍封面（完全对齐原项目）
  Future<void> _upBookCover(bool isFirst) async {
    try {
      if (_coverInitialized && !isFirst) {
        return;
      }

      final epubBook = await _getEpubBook();
      if (epubBook == null) return;
      final cover = epubBook.cover;
      if (cover == null) return;
      final coverBytes = epubBook.readBytes(cover.href);
      if (coverBytes == null) return;
      var coverImage = img.decodeImage(coverBytes);
      if (coverImage == null) return;

      // 获取封面路径（与原项目一致）
      if (_book.coverUrl == null || _book.coverUrl!.isEmpty) {
        _book.coverUrl = await _getCoverPath();
      }

      // 快速检查：如果封面已存在，直接返回
      if (isFirst && await File(_book.coverUrl!).exists()) {
        _coverInitialized = true;
        return;
      }

      // 只解码封面，不触碰正文中上百张图片
      // 超大封面先缩小再编码，避免同步 encodeJpg 在 UI isolate 上 OOM
      const maxCoverSize = 1200;
      if (coverImage.width > maxCoverSize || coverImage.height > maxCoverSize) {
        final scale =
            maxCoverSize /
            (coverImage.width > coverImage.height
                ? coverImage.width
                : coverImage.height);
        coverImage = img.copyResize(
          coverImage,
          width: (coverImage.width * scale).round(),
          height: (coverImage.height * scale).round(),
        );
      }
      final jpegBytes = img.encodeJpg(coverImage, quality: 90);

      // 保存封面文件
      final coverFile = File(_book.coverUrl!);
      await coverFile.writeAsBytes(jpegBytes);

      _coverInitialized = true;
    } catch (e) {
      AppLog().put('加载书籍封面失败', error: e);
    }
  }

  /// 获取封面文件路径（与原项目的 LocalBook.getCoverPath 一致）
  Future<String> _getCoverPath() async {
    // 使用应用文档目录存储封面
    // 格式: {appDir}/covers/{bookUrl_md5}.jpg

    final coversDir = Directory(await AppPaths.coversDir);

    // 使用 bookUrl 的 MD5 作为文件名
    final fileName = '${MD5Utils.md5Encode(_book.bookUrl)}.jpg';
    return '${coversDir.path}/$fileName';
  }

  /// 通过ID查找DOM元素（html库的Element没有getElementById方法，需手动遍历）
  dom.Element? _getElementById(dom.Element root, String id) {
    if (root.id == id) return root;
    for (final child in root.children) {
      final found = _getElementById(child, id);
      if (found != null) return found;
    }
    return null;
  }
}
