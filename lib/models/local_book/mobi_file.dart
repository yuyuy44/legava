/// MOBI 文件解析器 - 对应原 Android 项目的 MobiFile.kt
///
/// 负责：
/// - MOBI/KF8/KF6 格式书籍解析
/// - 章节列表提取
/// - 内容提取
/// - 封面提取
///
/// 使用 libs/mobi 模块进行解析（完全对齐原项目）
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:legava/constants/app_log.dart';
import 'package:legava/utils/app_i18n.dart'; // AppI18n
import 'package:legava/helpers/html_formatter.dart';

import '../../data/entities/book.dart';
import '../../data/entities/book_chapter.dart';
import 'base_local_book_parse.dart';
import '../../utils/file_utils.dart';
import '../../utils/md5_utils.dart';
import '../../libs/mobi/pdb_file.dart';
import '../../libs/mobi/mobi_reader.dart';
import '../../libs/mobi/mobi_book.dart';
import '../../libs/mobi/kf6_book.dart';
import '../../libs/mobi/kf8_book.dart';
import '../../libs/mobi/entities/toc.dart';
import '../../libs/mobi/entities/kf8_pos.dart';
import 'kindle_unpack_fallback.dart';

/// MOBI 文件解析器
class MobiFile implements BaseLocalBookParse {
  /// 当前书籍（同一路径再次调用时只更新引用，不清空解析缓存）
  Book book;

  /// 当前缓存对应的文件指纹：修改时间 + 长度
  String? _loadedFingerprint;

  /// MOBI 书籍对象（懒加载）
  MobiBook? _mobiBook;

  /// PDB 文件对象
  PDBFile? _pdbFile;

  /// 主解析器失败时的 kindle_unpack 兜底数据
  KindleUnpackFallbackBook? _fallback;

  bool _loadAttempted = false;

  /// 获取或创建 MobiFile 实例（单例模式，对应原项目 Line 15-25）
  static MobiFile? _instance;
  static String? _instanceBookUrl;

  static MobiFile _getInstance(Book book) {
    if (_instance == null || _instanceBookUrl != book.bookUrl) {
      _instance = MobiFile(book);
      _instanceBookUrl = book.bookUrl;
      return _instance!;
    }
    // 更新书籍引用
    _instance!._updateBook(book);
    return _instance!;
  }

  MobiFile(this.book);

  /// 更新书籍引用（内部方法）
  ///
  /// 上游用 CloseableCache 按 bookUrl 复用实例，这里只更新 Book 引用。
  /// 缓存失效由 [_mobiBookData] 按文件指纹判断，避免每次取目录/正文/图片
  /// 都重新读取并解析整本 MOBI。
  void _updateBook(Book book) {
    this.book = book;
  }

  void _resetParsedState() {
    _mobiBook = null;
    _fallback = null;
    _loadAttempted = false;
    _loadedFingerprint = null;
    _pdbFile?.close();
    _pdbFile = null;
  }

  static Future<String?> _fingerprint(String path) async {
    try {
      final stat = await File(path).stat();
      return '${stat.modified.microsecondsSinceEpoch}:${stat.size}';
    } catch (_) {
      return null;
    }
  }

  /// 读取 MOBI 文件（使用 libs/mobi 模块，对应原项目 MobiReader.readMobi）
  ///
  /// 异步以避免 PDBFile 文件读取阻塞主 isolate
  Future<MobiBook?> _readMobi() async {
    try {
      // 打开 PDB 文件（异步读取，避免阻塞主 isolate）
      _pdbFile = await PDBFile.create(book.bookUrl);

      // 创建 MobiReader 并解析
      final reader = MobiReader();
      _mobiBook = reader.readMobi(_pdbFile!);

      return _mobiBook;
    } catch (e) {
      AppLog().put('读取Mobi文件失败，尝试 kindle_unpack 兜底', error: e);
      _fallback = await KindleUnpackFallbackBook.tryLoad(book);
      return null;
    }
  }

  /// 获取 MOBI 书籍数据（懒加载，异步）
  Future<MobiBook?> get _mobiBookData async {
    final fingerprint = await _fingerprint(book.bookUrl);
    if (_loadedFingerprint != null &&
        fingerprint != null &&
        fingerprint != _loadedFingerprint) {
      _resetParsedState();
    }

    if (_mobiBook != null || _loadAttempted) {
      return _mobiBook;
    }
    _loadAttempted = true;
    _loadedFingerprint = fingerprint;
    _mobiBook = await _readMobi();
    return _mobiBook;
  }

  @override
  Future<void> upBookInfo(Book book) async {
    try {
      final instance = _getInstance(book);
      final mobiData = await instance._mobiBookData;

      if (instance._fallback case final fallback?) {
        book.name = fallback.title.isNotEmpty
            ? fallback.title
            : book.originName.replaceAll(
                RegExp(r'\.(mobi|azw|azw3)$', caseSensitive: false),
                '',
              );
        book.author =
            fallback.authors.firstOrNull ?? AppI18n.t('unknown_author');
        if (fallback.description.isNotEmpty) {
          book.intro = HtmlFormatter.format(fallback.description);
        }
        await instance._writeCoverBytes(fallback.cover);
        return;
      }

      if (mobiData == null) {
        // 重置单例（对应原项目 mFile = null）
        _instance = null;
        _instanceBookUrl = null;
        book.intro = AppI18n.t('book_import_error'); // 对应原项目 Line 90
        return;
      }

      // 更新封面
      await _upBookCover(mobiData);

      // 更新书籍信息（对应原项目 Line 298-312）
      final metadata = mobiData.getMetadata();
      final exth = mobiData.headers.exth;

      // 书名：优先从EXTH获取，否则从MobiHeader获取
      final exthTitle = exth['title'] as String?;
      book.name = (exthTitle != null && exthTitle.isNotEmpty)
          ? exthTitle
          : (metadata['title'] as String? ?? '');

      // 书名为空时使用 originName 去掉扩展名作为备选（对应原项目 Line 306-307）
      if (book.name.isEmpty) {
        book.name = book.originName.replaceAll(
          RegExp(r'\.(mobi|azw3)$', caseSensitive: false),
          '',
        );
      }

      // 更新作者（对应原项目 Line 308-309）
      // EXTH中creator字段存储作者信息，many=true表示可能有多个
      final creatorData = exth['creator'];
      if (creatorData is List && creatorData.isNotEmpty) {
        book.author = creatorData.first.toString().replaceAll(
          RegExp(r'^, |, $'),
          '',
        );
      } else if (creatorData is String && creatorData.isNotEmpty) {
        book.author = creatorData.replaceAll(RegExp(r'^, |, $'), '');
      } else {
        book.author = AppI18n.t('unknown_author');
      }

      // 更新简介（对应原项目 Line 310-312）
      // 原项目使用 HtmlFormatter.format(metadata.description) 格式化简介
      final description = exth['description'] as String?;
      if (description != null && description.isNotEmpty) {
        book.intro = HtmlFormatter.format(description);
      }
    } catch (e) {
      book.intro = AppI18n.t('book_import_error');
    }
  }

  /// 更新封面（对应原项目 Line 71-85）
  Future<void> _upBookCover(MobiBook mobiData, {bool fastCheck = false}) async {
    try {
      if (book.coverUrl == null || book.coverUrl!.isEmpty) {
        book.coverUrl = await _getCoverPath(book);
      }

      final coverPath = book.coverUrl;
      if (coverPath == null) return;

      if (fastCheck && File(coverPath).existsSync()) {
        return;
      }

      // 提取封面图片
      await _writeCoverBytes(await _extractCover(mobiData));
    } catch (e) {
      AppLog().put('加载书籍封面失败', error: e);
    }
  }

  Future<void> _writeCoverBytes(Uint8List? coverBytes) async {
    if (coverBytes == null || coverBytes.isEmpty) return;
    if (book.coverUrl == null || book.coverUrl!.isEmpty) {
      book.coverUrl = await _getCoverPath(book);
    }
    final coverPath = book.coverUrl;
    if (coverPath == null) return;
    await FileUtils.writeBytesAsync(coverPath, coverBytes);
  }

  /// 获取封面路径（对应原项目 LocalBook.getCoverPath Line 205-215）
  Future<String> _getCoverPath(Book book) async {
    // 1. 获取外部存储目录（对应原项目 appCtx.externalFiles）
    final externalDir = await getExternalStorageDirectory();
    if (externalDir == null) {
      // 降级方案：使用应用文档目录
      final docDir = await getApplicationDocumentsDirectory();
      return FileUtils.getPath(docDir.path, [
        'covers',
        '${MD5Utils.md5Encode16(book.bookUrl)}.jpg',
      ]);
    }

    // 2. 构建封面路径（对应原项目 FileUtils.getPath）
    return FileUtils.getPath(externalDir.path, [
      'covers',
      '${MD5Utils.md5Encode16(book.bookUrl)}.jpg',
    ]);
  }

  @override
  Future<List<BookChapter>> getChapterList(Book book) async {
    final mobiFile = _getInstance(book);
    return mobiFile._getChapterList();
  }

  /// 获取章节列表（对应原项目 Line 90-178）
  Future<List<BookChapter>> _getChapterList() async {
    final chapterList = <BookChapter>[];
    final mobiData = await _mobiBookData;

    if (_fallback != null) {
      return _fallback!.chapters;
    }

    if (mobiData == null) {
      return chapterList;
    }

    // 根据类型分别处理（对应原项目 when 语句）
    if (mobiData is KF8Book) {
      return _getChapterListKF8(mobiData, chapterList);
    } else if (mobiData is KF6Book) {
      return _getChapterListKF6(mobiData, chapterList);
    }

    return chapterList;
  }

  /// 获取 KF6 章节列表（对应原项目 getChapterListKF6）
  List<BookChapter> _getChapterListKF6(
    KF6Book kf6Book,
    List<BookChapter> chapterList,
  ) {
    final toc = kf6Book.toc;

    // 如果 sectionIdMap[0] 为 null，添加卷首章节
    if (kf6Book.sectionIdMap[0] == null) {
      final section = kf6Book.sections.firstOrNull;
      if (section != null) {
        final content = kf6Book.getSectionText(section);
        // 使用 package:html 提取标题（对齐原项目 Jsoup.parse）
        final document = html_parser.parse(content);
        final titleElement = document.querySelector('title');
        final title =
            titleElement?.text.trim() ?? AppI18n.t('volume_start_simple');
        final chapter = BookChapter();
        chapter.bookUrl = book.bookUrl;
        chapter.title = title;
        chapter.url = '0:${section.href}';
        chapterList.add(chapter);
      }
    }

    // 递归添加章节
    void append(TOC ref) {
      final chapter = BookChapter();
      chapter.bookUrl = book.bookUrl;
      chapter.title = ref.label;
      chapter.url = '${chapterList.length}:${ref.href}';
      chapter.isVolume = ref.subitems != null && ref.subitems!.isNotEmpty;

      final lastChapter = chapterList.lastOrNull;
      if (lastChapter != null &&
          lastChapter.isVolume &&
          lastChapter.url.split(':').last == chapter.url.split(':').last) {
        lastChapter.url = 'skip:${lastChapter.url}';
      }

      // 保存 nextUrl 变量
      lastChapter?.putVariable('nextUrl', chapter.url);

      chapterList.add(chapter);
      ref.subitems?.forEach(append);
    }

    toc.forEach(append);

    return chapterList;
  }

  /// 获取 KF8 章节列表（对应原项目 getChapterListKF8）
  List<BookChapter> _getChapterListKF8(
    KF8Book kf8Book,
    List<BookChapter> chapterList,
  ) {
    final toc = kf8Book.toc;

    // 如果 sectionIdMap[0] 为 null，添加卷首章节（对应原项目 Line 143-155）
    if (kf8Book.sectionIdMap[0] == null) {
      final section = kf8Book.sections
          .where((s) => s.href.isNotEmpty)
          .firstOrNull;
      if (section != null) {
        final content = kf8Book.getSectionText(section);
        // 使用 package:html 提取标题（对齐原项目 Jsoup.parse）
        final document = html_parser.parse(content);
        final titleElement = document.querySelector('title');
        final title =
            titleElement?.text.trim() ?? AppI18n.t('volume_start_simple');
        final chapter = BookChapter();
        chapter.bookUrl = book.bookUrl;
        chapter.title = title;
        chapter.url = '0:${section.href}';
        chapterList.add(chapter);
      }
    }

    // 递归添加章节
    void append(TOC ref) {
      final chapter = BookChapter();
      chapter.bookUrl = book.bookUrl;
      chapter.title = ref.label;
      chapter.url = '${chapterList.length}:${ref.href}';
      chapter.isVolume = ref.subitems != null && ref.subitems!.isNotEmpty;

      final lastChapter = chapterList.lastOrNull;
      if (lastChapter != null &&
          lastChapter.isVolume &&
          lastChapter.url.split(':').last == chapter.url.split(':').last) {
        lastChapter.url = 'skip:${lastChapter.url}';
      }

      // 保存 nextUrl 变量
      lastChapter?.putVariable('nextUrl', chapter.url);

      chapterList.add(chapter);
      ref.subitems?.forEach(append);
    }

    toc.forEach(append);

    return chapterList;
  }

  @override
  Future<String?> getContent(Book book, BookChapter chapter) async {
    final mobiFile = _getInstance(book);
    return mobiFile._getContent(chapter);
  }

  /// 获取章节内容（对应原项目 Line 180-250）
  Future<String?> _getContent(BookChapter chapter) async {
    final mobiData = await _mobiBookData;

    if (_fallback != null) {
      return _fallback!.content(chapter);
    }

    if (mobiData == null) {
      return null;
    }

    // 根据类型分别处理（对应原项目 when 语句）
    if (mobiData is KF8Book) {
      return _getContentKF8(mobiData, chapter);
    } else if (mobiData is KF6Book) {
      return _getContentKF6(mobiData, chapter);
    }

    return null;
  }

  /// 获取 KF6 章节内容（对应原项目 getContentKF6）
  String? _getContentKF6(KF6Book kf6Book, BookChapter chapter) {
    if (chapter.isVolume && chapter.url.startsWith('skip:')) return '';

    // url 形如 "序号:filepos:数值"，需取第一个冒号之后的完整 href
    // （KF6 的 section href 为 filepos:数值，含冒号，不能简单 split(':').last）
    final href = chapter.url.substring(chapter.url.indexOf(':') + 1);
    var section = kf6Book.getSectionByHref(href);
    if (section == null) return null;

    final nextRaw = chapter.getVariable('nextUrl');
    final nextSectionHref = nextRaw.isNotEmpty
        ? nextRaw.substring(nextRaw.indexOf(':') + 1)
        : '';

    final sb = StringBuffer();
    sb.write(kf6Book.getSectionText(section));

    while (true) {
      final nextSection = section?.next;
      if (nextSection == null) break;
      section = nextSection;
      if (section.href == nextSectionHref) break;
      if (kf6Book.sectionIdMap[section.index] != null) break;
      sb.write(kf6Book.getSectionText(section));
    }

    // 使用 html 解析并清理（对应原项目 Line 206-214）
    final soup = html_parser.parse(sb.toString());

    // 删除title标签（对应原项目 soup.select("title").remove()）
    soup.querySelectorAll('title').forEach((e) => e.remove());
    // 删除隐藏元素（html 包不支持 *= 子串属性选择器，改为按 style 属性过滤）
    soup
        .querySelectorAll('[style]')
        .where((e) {
          final style = e.attributes['style'] ?? '';
          return style.toLowerCase().contains('display:none');
        })
        .toList()
        .forEach((e) => e.remove());

    // 处理img[recindex]属性（对应原项目 Line 210-213）
    // KF6内容中img标签使用recindex属性引用图片，需转换为src属性
    soup.querySelectorAll('img[recindex]').forEach((imgElement) {
      final recindex = imgElement.attributes['recindex'];
      imgElement.attributes.clear();
      if (recindex != null) {
        imgElement.attributes['src'] = 'recindex:$recindex';
      }
    });

    return _format(soup.outerHtml);
  }

  /// 获取 KF8 章节内容（对应原项目 getContentKF8）
  String? _getContentKF8(KF8Book kf8Book, BookChapter chapter) {
    if (chapter.isVolume && chapter.url.startsWith('skip:')) return '';

    // url 形如 "序号:kindle:pos:fid:...:off:..."，需取第一个冒号之后的完整 href
    final href = chapter.url.substring(chapter.url.indexOf(':') + 1);
    var section = kf8Book.getSectionByHref(href);
    if (section == null) return null;

    final nextRaw = chapter.getVariable('nextUrl');
    final nextSectionHref = nextRaw.isNotEmpty
        ? nextRaw.substring(nextRaw.indexOf(':') + 1)
        : '';
    KF8Pos? nextPos;

    if (nextSectionHref.isNotEmpty) {
      nextPos = kf8Book.parsePosURI(nextSectionHref);
    }

    final sb = StringBuffer();
    sb.write(kf8Book.getTextByHref(href, nextSectionHref));

    while (true) {
      // 检查是否到达下一个章节位置
      if (nextPos != null &&
          section!.frags.any((f) => f.index == nextPos!.fid)) {
        break;
      }

      final nextSection = section!.next;
      if (nextSection == null) break;

      section = nextSection;

      // 跳过非线性章节
      if (!section.linear) continue;

      if (section.href == nextSectionHref) break;
      if (kf8Book.sectionIdMap[section.index] != null) break;

      sb.write(kf8Book.getSectionText(section));
    }

    // 使用 html 解析并清理（对应原项目 Line 244-247）
    final soup = html_parser.parse(sb.toString());

    // 删除title标签（对应原项目 soup.select("title").remove()）
    soup.querySelectorAll('title').forEach((e) => e.remove());
    // 删除隐藏元素（html 包不支持 *= 子串属性选择器，改为按 style 属性过滤）
    soup
        .querySelectorAll('[style]')
        .where((e) {
          final style = e.attributes['style'] ?? '';
          return style.toLowerCase().contains('display:none');
        })
        .toList()
        .forEach((e) => e.remove());

    return _format(soup.outerHtml);
  }

  /// 格式化 HTML（对应原项目 format Line 252-256）
  /// 原项目调用 HtmlFormatter.formatKeepImg 后再移除声明
  String _format(String html) {
    return HtmlFormatter.formatKeepImg(html)
        .replaceAll(RegExp(r'<\?xml[^>]*\?>'), '') // 移除 XML 声明
        .replaceAll(RegExp(r'<!DOCTYPE[^>]*>'), ''); // 移除 DOCTYPE 声明
  }

  @override
  Future<Uint8List?> getImage(Book book, String href) async {
    final mobiFile = _getInstance(book);
    return mobiFile._getImage(href);
  }

  /// 获取图片（对应原项目 Line 258-272）
  Future<Uint8List?> _getImage(String href) async {
    final mobiData = await _mobiBookData;

    if (_fallback != null) {
      return _fallback!.image(href);
    }

    if (mobiData == null) {
      return null;
    }

    // 根据类型分别处理（对应原项目 when 语句）
    if (mobiData is KF8Book) {
      return _getImageKF8(mobiData, href);
    } else if (mobiData is KF6Book) {
      return _getImageKF6(mobiData, href);
    }

    return null;
  }

  /// 获取 KF6 图片（对应原项目 getImageKF6）
  Uint8List? _getImageKF6(KF6Book kf6Book, String href) {
    return kf6Book.getResourceByHref(href);
  }

  /// 获取 KF8 图片（对应原项目 getImageKF8）
  Uint8List? _getImageKF8(KF8Book kf8Book, String href) {
    return kf8Book.getResourceByHref(href);
  }

  /// 提取封面图片
  ///
  /// EXTH coverOffset 是资源块索引，必须经 MobiBook.getCover() 加
  /// resourceStart 才能取到正确的 PDB record；直接读 coverOffset 会错位。
  Future<Uint8List?> _extractCover(MobiBook mobiData) async {
    try {
      final cover = mobiData.getCover();
      if (cover == null || cover.isEmpty) return null;
      return Uint8List.fromList(cover);
    } catch (e) {
      // 提取 MOBI 封面失败
      return null;
    }
  }

  /// 清除缓存
  static void clear() {
    _instance?._resetParsedState();
    _instance = null;
    _instanceBookUrl = null;
  }
}
