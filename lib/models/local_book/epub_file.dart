/// EPUB文件解析器 - 对应原 Android 项目的 model/localBook/EpubFile.kt
///
/// 负责解析EPUB格式电子书，支持目录、章节内容和图片提取
library;

import 'dart:io';
import 'package:epub_plus/epub_plus.dart';
import 'package:image/image.dart' as img; // 图片处理库
import 'package:path_provider/path_provider.dart'; // 路径提供者
import '../../data/entities/book.dart';
import '../../data/entities/book_chapter.dart';
import 'base_local_book_parse.dart';
import '../../utils/md5_utils.dart';
import '../../helpers/html_formatter.dart';

/// EPUB文件解析器
class EpubFile implements BaseLocalBookParse {
  Book _book;

  // 单例模式
  static EpubFile? _instance;

  // EPUB书籍对象
  EpubBook? _epubBook;

  // 是否已初始化封面
  bool _coverInitialized = false;

  EpubFile._(this._book) {
    _upBookCover(true);
  }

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
  Future<EpubBook?> _readEpub() async {
    try {
      final file = File(_book.bookUrl);
      if (!file.existsSync()) {
        throw Exception('文件不存在: ${_book.bookUrl}');
      }

      // 使用epubx库读取EPUB文件
      final bytes = await file.readAsBytes();
      final epubBook = await EpubReader.readBook(bytes);

      return epubBook;
    } catch (e) {
      print('读取EPUB文件失败: $e');
      return null;
    }
  }

  /// 内部方法：获取EPUB书籍对象（懒加载）
  Future<EpubBook?> _getEpubBook() async {
    _epubBook ??= await _readEpub();
    return _epubBook;
  }

  /// 内部方法：获取章节列表
  Future<List<BookChapter>> _getChapterList() async {
    try {
      final epubBook = await _getEpubBook();
      if (epubBook == null) {
        return [];
      }

      final chapters = <BookChapter>[];

      // 从TOC（目录）中获取章节
      if (epubBook.chapters.isNotEmpty) {
        await _parseChaptersFromToc(epubBook.chapters, chapters, 0);
      } else if (epubBook.content?.html != null) {
        // 如果没有TOC，从HTML文件中提取
        _parseChaptersFromHtml(epubBook.content!.html, chapters);
      }

      // 设置章节索引和URL
      for (int i = 0; i < chapters.length; i++) {
        chapters[i].index = i;
        chapters[i].bookUrl = _book.bookUrl;

        // 生成唯一URL
        final url = '${chapters[i].url}#$i';
        chapters[i].url = MD5Utils.md5Encode(url).substring(0, 16);
      }

      return chapters;
    } catch (e) {
      print('解析EPUB章节列表失败: $e');
      return [];
    }
  }

  /// 从TOC解析章节
  Future<void> _parseChaptersFromToc(
    List<EpubChapter> tocChapters,
    List<BookChapter> chapters,
    int startIndex,
  ) async {
    for (final tocChapter in tocChapters) {
      final title = tocChapter.title ?? '未知章节';

      // epub_plus中，章节的URL可以从htmlContent推断，或者使用title作为标识
      // 这里我们使用标题的MD5作为唯一标识
      final url = MD5Utils.md5Encode(title).substring(0, 16);

      final chapter = BookChapter(title: title, url: url);

      chapters.add(chapter);

      // 递归处理子章节
      if (tocChapter.subChapters.isNotEmpty) {
        await _parseChaptersFromToc(
          tocChapter.subChapters,
          chapters,
          chapters.length,
        );
      }
    }
  }

  /// 从HTML文件解析章节
  void _parseChaptersFromHtml(
    Map<String, EpubContentFile> htmlFiles,
    List<BookChapter> chapters,
  ) {
    int index = 0;
    htmlFiles.forEach((href, contentFile) {
      final fileName = href
          .split('/')
          .last
          .replaceAll('.html', '')
          .replaceAll('.xhtml', '');

      final chapter = BookChapter(title: '第${index + 1}章', url: href);

      chapters.add(chapter);
      index++;
    });
  }

  /// 内部方法：获取章节内容
  Future<String?> _getContent(BookChapter chapter) async {
    try {
      final epubBook = await _getEpubBook();
      if (epubBook == null || epubBook.content?.html == null) {
        return null;
      }

      // 根据URL查找对应的HTML内容
      // epub_plus中，我们需要遍历所有章节找到匹配的章节
      EpubChapter? matchedChapter;

      matchedChapter = _findChapterByTitle(epubBook.chapters, chapter.title);

      if (matchedChapter == null || matchedChapter.htmlContent == null) {
        return null;
      }

      // 获取HTML内容（epub_plus中htmlContent是String类型）
      String content = matchedChapter.htmlContent!;

      // 格式化HTML
      content = HtmlFormatter.format(content);

      return content;
    } catch (e) {
      print('获取EPUB章节内容失败: $e');
      return null;
    }
  }

  /// 内部方法：获取图片
  Future<List<int>?> _getImage(String href) async {
    try {
      final epubBook = await _getEpubBook();
      if (epubBook == null || epubBook.content?.images == null) {
        return null;
      }

      // 解码URL
      final decodedHref = Uri.decodeComponent(href);

      // 查找图片
      final image =
          epubBook.content!.images[decodedHref] ??
          epubBook.content!.images[href];

      if (image == null) {
        return null;
      }

      // epub_plus中，EpubByteContentFile的content字段是Uint8List
      return image.content;
    } catch (e) {
      print('获取EPUB图片失败: $e');
      return null;
    }
  }

  /// 内部方法：更新书籍信息
  Future<void> _upBookInfo() async {
    try {
      final epubBook = await _getEpubBook();
      if (epubBook == null) {
        return;
      }

      // 更新书名
      if (epubBook.title != null && epubBook.title!.isNotEmpty) {
        _book.name = epubBook.title!;
      }

      // 更新作者
      if (epubBook.author != null && epubBook.author!.isNotEmpty) {
        _book.author = epubBook.author!;
      }

      // 更新简介（epub_plus中使用schema?.package?.metadata?.description字段）
      final summary = epubBook.schema?.package?.metadata?.description;
      if (summary != null && summary.isNotEmpty) {
        _book.intro = summary;
      }

      // 更新封面
      _upBookCover(false);
    } catch (e) {
      print('更新EPUB书籍信息失败: $e');
    }
  }

  /// 更新书籍封面（完全对齐原项目）
  Future<void> _upBookCover(bool isFirst) async {
    try {
      if (_coverInitialized && !isFirst) {
        return;
      }

      final epubBook = await _getEpubBook();
      if (epubBook == null || epubBook.coverImage == null) {
        return;
      }

      // 获取封面路径（与原项目一致）
      if (_book.coverUrl == null || _book.coverUrl!.isEmpty) {
        _book.coverUrl = await _getCoverPath();
      }

      // 快速检查：如果封面已存在，直接返回
      if (isFirst && File(_book.coverUrl!).existsSync()) {
        _coverInitialized = true;
        return;
      }

      // 解码 EPUB 封面图片（epub_plus的coverImage是Image类型）
      final coverImage = epubBook.coverImage!;

      // Image类型可以直接编码为JPEG
      final jpegBytes = img.encodeJpg(coverImage, quality: 90);

      // 保存封面文件
      final coverFile = File(_book.coverUrl!);
      await coverFile.writeAsBytes(jpegBytes);

      print('EPUB封面保存成功: ${_book.coverUrl}');

      _coverInitialized = true;
    } catch (e) {
      print('更新EPUB封面失败: $e');
    }
  }

  /// 获取封面文件路径（与原项目的 LocalBook.getCoverPath 一致）
  Future<String> _getCoverPath() async {
    // 使用应用文档目录存储封面
    // 格式: {appDir}/covers/{bookUrl_md5}.jpg

    final appDir = await getApplicationDocumentsDirectory();
    final coversDir = Directory('${appDir.path}/covers');

    // 创建目录（如果不存在）
    if (!await coversDir.exists()) {
      await coversDir.create(recursive: true);
    }

    // 使用 bookUrl 的 MD5 作为文件名
    final fileName = '${MD5Utils.md5Encode(_book.bookUrl)}.jpg';
    return '${coversDir.path}/$fileName';
  }

  /// 根据标题查找章节
  EpubChapter? _findChapterByTitle(List<EpubChapter> chapters, String title) {
    for (final chapter in chapters) {
      if (chapter.title == title) {
        return chapter;
      }

      // 递归搜索子章节
      if (chapter.subChapters.isNotEmpty) {
        final found = _findChapterByTitle(chapter.subChapters, title);
        if (found != null) {
          return found;
        }
      }
    }
    return null;
  }
}
