/// 本地书籍服务 - 对应原 Android 项目的 model/localBook/LocalBook.kt
///
/// 负责本地书籍的导入、解析、章节识别等功能
library;

import 'package:legava/generated/i18n_keys.dart';
import 'dart:async';
import 'dart:io';
import 'dart:convert'; // jsonEncode, jsonDecode
import 'package:legava/data/app_database.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart'; // 路径提供者
import 'package:archive/archive_io.dart'; // 压缩/解压库
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_chapter.dart'; // BookChapter
import '../exceptions/toc_empty_exception.dart'; // TocEmptyException
import 'package:legava/constants/constants.dart';
// Book扩展方法
import 'package:legava/helpers/book/book_help.dart'; // BookHelp
import 'package:legava/helpers/book/book_extensions.dart'; // BookExtensions (isEpub等)
import 'package:legava/helpers/book/content_processor.dart'; // ContentProcessor
import 'package:legava/helpers/config/app_config.dart'; // AppConfig
import 'package:legava/helpers/app_webdav.dart'; // AppWebDav
import 'package:legava/helpers/book/local_book_restore.dart'; // WebDAV 自动恢复策略
import 'package:legava/utils/js_engine/js_engine_manager.dart'; // JsEngineManager
import 'package:legava/utils/archive_utils.dart'; // ArchiveUtils
import 'package:legava/models/analyze_rule/analyze_url.dart'; // AnalyzeUrl
import 'package:legava/models/remote/remote_book.dart'; // RemoteBook
import 'package:legava/models/local_book/text_file.dart'; // TextFile解析器
import 'package:legava/models/local_book/epub_file.dart'; // EpubFile解析器
import 'package:legava/models/local_book/pdf_file.dart'; // PdfFile解析器
import 'package:legava/models/local_book/mobi_file.dart'; // MobiFile解析器
import 'package:legava/models/local_book/umd_file.dart'; // UmdFile解析器
import 'package:legava/utils/md5_utils.dart'; // MD5Utils
import 'package:legava/utils/string_extensions.dart'; // isAbsUrl / isDataUrl
import 'package:legava/utils/file_utils.dart'; // FileUtils
import 'package:legava/utils/app_i18n.dart'; // AppI18n
import 'package:legava/exceptions/empty_file_exception.dart'; // EmptyFileException

import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'local_book.g.dart';

// BaseLocalBookParse接口

/// LocalBook 工具类（静态方法）
class LocalBookUtils {
  /// 获取本地书籍文件的最后修改时间（对应原项目 getLastModified）
  ///
  /// 返回文件最后修改时间的毫秒时间戳
  static Future<int?> getLastModified(Book book) async {
    if (!book.isLocal) {
      return null;
    }

    try {
      final file = File(book.bookUrl);
      if (await file.exists()) {
        final stat = await file.stat();
        return stat.modified.millisecondsSinceEpoch;
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  /// 检查文件是否已在书架上（对应原项目 isOnBookShelf Line 459-463）
  ///
  /// [fileName] 文件名
  /// 返回 true 如果该文件名的书籍已在书架上
  static Future<bool> isOnBookShelf(String fileName) async {
    try {
      return await appDb.bookDao.hasFile(fileName);
    } catch (e) {
      return false;
    }
  }

  /// 获取章节列表（对应原项目 LocalBook.getChapterList Line 119-160）
  ///
  /// 根据书籍格式调用相应的解析器，并进行后处理：
  /// 1. 章节列表去重（基于 url+title）
  /// 2. 空标题填充为"无标题章节"
  /// 3. 设置章节 index
  /// 4. 应用替换规则
  /// 5. 设置 durChapterTitle 和 latestChapterTitle
  /// [book] 书籍实体
  /// 返回：章节列表
  static Future<List<BookChapter>> getChapterList(Book book) async {
    try {
      // 根据文件扩展名选择解析器（对应原项目 Line 120-139）
      final extension = book.bookUrl.split('.').last.toLowerCase();

      List<BookChapter> chapters;

      switch (extension) {
        case 'epub':
          chapters = await EpubFile.parseChapterList(book);
          break;
        case 'pdf':
          chapters = await PdfFile.parseChapterList(book);
          break;
        case 'mobi':
        case 'azw':
        case 'azw3':
          final mobiFile = MobiFile(book);
          chapters = await mobiFile.getChapterList(book);
          break;
        case 'umd':
          final umdFile = UmdFile(book);
          chapters = await umdFile.getChapterList(book);
          break;
        default:
          // 默认为 TXT 格式
          chapters = await TextFile.parseChapterList(book);
          break;
      }

      // 空目录要抛（对应原项目 Line 140-142）
      if (chapters.isEmpty) {
        throw TocEmptyException(AppI18n.t('chapter_list_empty'));
      }

      // 后处理（对应原项目 Line 141-159）

      // 1. 章节列表去重（对应原项目 ArrayList(LinkedHashSet(chapters))）
      //
      // 去重键是 **url 一个字段**：`BookChapter.equals` 是
      // `other.url == url`（`BookChapter.kt:89-94`），本端 `operator ==` 同样如此。
      // 早期用 `'${url}_${title}'`，与实体自身的相等性定义矛盾——
      // 同一个 url、标题不同的条目会被当成两条保留，章节总数与 index 编号都不同。
      final seen = <String>{};
      chapters = chapters.where((ch) {
        if (seen.contains(ch.url)) return false;
        seen.add(ch.url);
        return true;
      }).toList();

      // 2. 空标题填充 + 3. 设置章节 index（对应原项目 Line 145-149）
      for (int i = 0; i < chapters.length; i++) {
        chapters[i].index = i;
        if (chapters[i].title.isEmpty) {
          chapters[i].title = AppI18n.t('untitled_chapter');
        }
      }

      // 4. 应用替换规则（对应原项目 Line 151-156）
      final replaceRules = (await ContentProcessor.getAsync(
        book,
      )).getTitleReplaceRules();

      // 5. 设置 durChapterTitle 和 latestChapterTitle（对应原项目 Line 152-158）
      final durChapterIndex = book.durChapterIndex;
      final useReplace = book.getUseReplaceRule();
      if (durChapterIndex < chapters.length) {
        book.durChapterTitle = chapters[durChapterIndex].getDisplayTitle(
          replaceRules: replaceRules,
          useReplace: useReplace,
        );
      } else if (chapters.isNotEmpty) {
        book.durChapterTitle = chapters.last.getDisplayTitle(
          replaceRules: replaceRules,
          useReplace: useReplace,
        );
      }

      final totalChapterNum = book.simulatedTotalChapterNum();
      final latestIndex =
          totalChapterNum > 0 && totalChapterNum <= chapters.length
          ? totalChapterNum - 1
          : chapters.length - 1;
      if (latestIndex >= 0 && latestIndex < chapters.length) {
        book.latestChapterTitle = chapters[latestIndex].getDisplayTitle(
          replaceRules: replaceRules,
          useReplace: useReplace,
        );
      }

      book.totalChapterNum = chapters.length;
      book.latestChapterTime = DateTime.now().millisecondsSinceEpoch;

      return chapters;
    } catch (e) {
      rethrow;
    }
  }

  /// 获取章节内容（对应原项目 LocalBook.getContent Line 145-179）
  ///
  /// 根据书籍格式调用相应的解析器获取章节内容
  /// [book] 书籍实体
  /// [chapter] 章节实体
  /// 返回：章节内容字符串，如果不存在则返回 null
  static Future<String?> getContent(Book book, BookChapter chapter) async {
    try {
      // 根据文件扩展名选择解析器（对应原项目 Line 146-176）
      final extension = book.bookUrl.split('.').last.toLowerCase();

      String? content;

      switch (extension) {
        case 'epub':
          content = await EpubFile.parseContent(book, chapter);
          break;
        case 'pdf':
          content = await PdfFile.parseContent(book, chapter);
          break;
        case 'mobi':
        case 'azw':
        case 'azw3':
          final mobiFile = MobiFile(book);
          content = await mobiFile.getContent(book, chapter);
          break;
        case 'umd':
          final umdFile = UmdFile(book);
          content = await umdFile.getContent(book, chapter);
          break;
        default:
          // 默认为 TXT 格式
          content = await TextFile.parseContent(book, chapter);
          break;
      }

      // Epub 内容 HTML 反转义（对应原项目 Line 190-196）
      // 原项目：content.replace("&lt;img", "&lt; img", true)
      //         + StringEscapeUtils.unescapeHtml4(content)
      if (book.isEpub) {
        if (content != null && content.contains('&')) {
          content = content.replaceAll('&lt;img', '&lt; img');
          content = unescapeHtml4(content);
        }
      }

      if (content == null || content.isEmpty) {
        return null;
      }

      return content;
    } catch (e) {
      AppLog().put('获取本地书籍内容失败', error: e);
      return null;
    }
  }

  /// HTML4 实体反转义（对应原项目 StringEscapeUtils.unescapeHtml4）
  ///
  /// 支持数字实体引用（&#123; &#x1A;）和命名实体引用
  static String unescapeHtml4(String html) {
    final result = StringBuffer();
    int i = 0;
    while (i < html.length) {
      if (html[i] == '&' && i + 1 < html.length) {
        // 尝试找到分号结束
        int semiIndex = html.indexOf(';', i + 1);
        if (semiIndex != -1 && semiIndex - i <= 12) {
          final entity = html.substring(i, semiIndex + 1);
          final decoded = _decodeHtmlEntity(entity);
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
  static String? _decodeHtmlEntity(String entity) {
    if (entity.length < 3 || !entity.endsWith(';')) return null;

    final content = entity.substring(1, entity.length - 1); // 去掉 & 和 ;

    // 数字实体引用 &#123; 或 &#x1A;
    if (content.startsWith('#')) {
      final numPart = content.substring(1);
      if (numPart.isEmpty) return null;
      int? codePoint;
      if (numPart.toLowerCase().startsWith('x')) {
        codePoint = int.tryParse(numPart.substring(1), radix: 16);
      } else {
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
    'lt': 0x003C,
    'gt': 0x003E,
    'amp': 0x0026,
    'quot': 0x0022,
    'apos': 0x0027,
    'OElig': 0x0152,
    'oelig': 0x0153,
    'Scaron': 0x0160,
    'scaron': 0x0161,
    'Yuml': 0x0178,
    'circ': 0x02C6,
    'tilde': 0x02DC,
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
    'ensp': 0x2002,
    'emsp': 0x2003,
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
    'bull': 0x2022,
    'hellip': 0x2026,
    'permil': 0x2030,
    'prime': 0x2032,
    'Prime': 0x2033,
    'lsaquo': 0x2039,
    'rsaquo': 0x203A,
    'oline': 0x203E,
    'frasl': 0x2044,
    'euro': 0x20AC,
    'image': 0x2111,
    'weierp': 0x2118,
    'real': 0x211C,
    'trade': 0x2122,
    'alefsym': 0x2135,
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
    'lceil': 0x2308,
    'rceil': 0x2309,
    'lfloor': 0x230A,
    'rfloor': 0x230B,
    'lang': 0x2329,
    'rang': 0x232A,
    'loz': 0x25CA,
    'spades': 0x2660,
    'clubs': 0x2663,
    'hearts': 0x2665,
    'diams': 0x2666,
  };

  /// 保存书籍文件（对应原项目 Line 293: LocalBook.saveBookFile）
  ///
  /// **参数**：
  /// - `fileStream`: 文件流
  /// - `fileName`: 文件名
  ///
  /// **返回**：文件路径（字符串）
  ///
  /// **异常**：IO 错误、权限错误等
  static Future<String> saveBookFile(
    Stream<List<int>> fileStream,
    String fileName,
  ) async {
    try {
      // 1. 获取书籍保存目录（对齐原项目 AppConfig.defaultBookTreeUri 配置）
      // 若用户配置了 defaultBookTreeUri 则使用配置值，否则使用平台默认路径：
      // - 桌面平台：可执行文件所在目录下的 book 子目录
      // - 移动平台：应用文档目录下的 book 子目录
      final bookDir = await _getBooksSaveDir();

      // 2. 生成唯一的文件名（避免冲突，对应原项目 Line 295-301）
      String safeFileName = fileName;
      final filePath = path.join(bookDir.path, safeFileName);
      var counter = 1;

      while (await File(filePath).exists()) {
        // 如果文件已存在，添加序号
        final extension = path.extension(fileName);
        final nameWithoutExt = path.basenameWithoutExtension(fileName);
        safeFileName = '${nameWithoutExt}_($counter)$extension';
        counter++;
      }

      final finalFilePath = path.join(bookDir.path, safeFileName);

      // 3. 写入文件流（对应原项目 FileOutputStream.write）
      final file = File(finalFilePath);
      final sink = file.openWrite();
      await sink.addStream(fileStream);
      await sink.close();

      return finalFilePath;
    } catch (e) {
      rethrow;
    }
  }

  /// 获取书籍保存目录
  ///
  /// 优先使用用户配置的 `defaultBookTreeUri`（对应原项目 AppConfig.defaultBookTreeUri），
  /// 未配置时回退到平台默认路径：
  /// - 桌面平台（Windows/macOS）：可执行文件所在目录下的 book 子目录
  /// - 移动平台：应用文档目录下的 book 子目录
  static Future<Directory> _getBooksSaveDir() async {
    final defaultBookTreeUri = AppConfig.instance.prefs.getString(
      'defaultBookTreeUri',
    );
    if (defaultBookTreeUri != null && defaultBookTreeUri.isNotEmpty) {
      // 用户已配置书籍保存位置
      final dir = Directory(defaultBookTreeUri);
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      return dir;
    }

    // 使用平台默认路径
    Directory booksDir;
    if (Platform.isWindows || Platform.isMacOS) {
      // 桌面平台：可执行文件所在目录下的 book 子目录
      final executablePath = Platform.resolvedExecutable;
      booksDir = Directory(path.join(path.dirname(executablePath), 'book'));
    } else {
      // 移动平台：应用文档目录下的 book 子目录
      final appDir = await getApplicationDocumentsDirectory();
      booksDir = Directory(path.join(appDir.path, 'book'));
    }
    if (!await booksDir.exists()) {
      await booksDir.create(recursive: true);
    }
    return booksDir;
  }

  /// 导入书籍文件（对应原项目 Line 231-260: LocalBook.importFile）
  ///
  /// **参数**：
  /// - `filePath`: 文件路径
  ///
  /// **返回**：导入的 Book 实体
  ///
  /// **异常**：解析错误、格式不支持等
  static Future<Book> importFile(String filePath) async {
    try {
      // 1. 获取文件信息（对应原项目 Line 234-238）
      final file = File(filePath);
      if (!await file.exists()) {
        throw Exception(I18nFmt.fileNotExists(filePath));
      }

      final stat = await file.stat();
      if (stat.size == 0) {
        // 对应原项目 LocalBook.kt L287/L320: throw EmptyFileException(...)
        // 消息沿用本端的 i18n 文案（上游是英文硬编码 "Unexpected empty File"）
        throw EmptyFileException(AppI18n.t('file_is_empty'));
      }

      final fileName = path.basename(filePath);
      final updateTime = stat.modified.millisecondsSinceEpoch;

      // 2. 检查书籍是否已存在（对应原项目 Line 239）
      var book = await appDb.bookDao.getBook(filePath);

      if (book == null) {
        // 3. 新书籍：分析书名和作者（对应原项目 Line 241-250）
        final nameAuthor = await _analyzeNameAuthor(fileName);

        book = Book(
          type: BookType.text | BookType.local,
          bookUrl: filePath,
          name: nameAuthor.$1,
          author: nameAuthor.$2,
          originName: fileName,
          latestChapterTime: updateTime,
          order: await _getMinOrder() - 1,
          durChapterTime: DateTime.now().millisecondsSinceEpoch,
          canUpdate: false,
        );

        // 4. 更新书籍信息（封面、简介等）（对应原项目 Line 251）
        await upBookInfo(book);

        // 5. 保存到数据库（对应原项目 Line 252）
        await appDb.bookDao.insertBook(book: book);
      } else {
        // 6. 已有书籍：删除旧数据并更新（对应原项目 Line 253-260）
        await _deleteBook(book, false);

        // 7. 更新书籍信息（对应原项目 Line 255）
        await upBookInfo(book);

        // 8. 触发 isLocalModified（对应原项目 Line 257）
        book = book.copyWith(latestChapterTime: 0);

        // 9. 删除原有章节（对应原项目 Line 259）
        await appDb.bookChapterDao.deleteByBook(book.bookUrl);

        // 10. 重新插入书籍（对应原项目隐式操作）
        await appDb.bookDao.insertBook(book: book);
      }

      // 11. 加载目录并填充「最新章节」
      // 注意：upBookInfo 只解析封面/简介等元信息，不涉及章节列表，
      // 若不在此处加载目录，书架上该书的最新章节会一直为空，
      // 必须打开书籍详情后才会显示。
      book = await _refreshLatestChapter(book);

      // 导入后自动上传到 WebDav（对应上游 LocalBook.kt importFile/importFiles）。
      // 所有 UI 导入路径都汇入本静态方法，上传必须挂在这里；此前只挂在
      // LocalBookNotifier.importFiles 上，而那条链路没有 UI 调用，开关形同虚设。
      unawaited(autoUploadToWebDav([book]));

      return book;
    } catch (e) {
      AppLog().put('ImportFile Error', error: e);
      rethrow;
    }
  }

  /// 导入后自动上传到 WebDav
  ///
  /// 开关关闭或未配置 WebDav 时直接返回。上传失败只记日志，不影响导入结果。
  ///
  /// 只处理本地书：上传成功后 `origin` 会带上 `webDavTag`，仍被认作本地书，
  /// 章节解析与阅读行为不变。这条链路让「A 机导入 → 自动上传 → B 机恢复时
  /// 自动下载」自然成立，不必再手动点一次上传。
  static Future<void> autoUploadToWebDav(List<Book> books) async {
    if (books.isEmpty) return;
    if (!AppConfig.instance.webDavBookAutoUpload) return;
    final manager = AppWebDav().defaultBookWebDav;
    if (manager == null) return;
    for (final book in books) {
      if (!book.isLocal) continue;
      try {
        await manager.upload(book);
      } catch (e) {
        AppLog().put('上传书籍到 WebDav 失败: ${book.name}\n$e', error: e);
      }
    }
  }

  /// 加载目录并用最后一章填充「最新章节」，返回更新后的书籍
  ///
  /// [upBookInfo] 不解析章节列表，故导入后需单独加载一次目录，
  /// 使书架能直接显示最新章节，而不必等用户打开书籍。
  ///
  /// 目录加载失败不应影响导入结果，因此捕获异常后原样返回。
  static Future<Book> _refreshLatestChapter(Book book) async {
    try {
      final chapters = await getChapterList(book);
      if (chapters.isEmpty) return book;

      final updated = book.copyWith(
        latestChapterTitle: chapters.last.title,
        totalChapterNum: chapters.length,
      );
      await appDb.bookDao.updateBook(book: updated);
      return updated;
    } catch (e) {
      return book;
    }
  }

  /// 分析文件名提取书名和作者（对应原项目 Line 337-375: analyzeNameAuthor）
  static Future<(String, String)> _analyzeNameAuthor(String fileName) async {
    // 去除扩展名（对应原项目 Line 338: fileName.substringBeforeLast(".")）
    // 注意：必须只移除最后一个 "." 后的部分（扩展名），
    // 不能用 split('.').first，否则文件名 "my.book.name.txt" 会变成 "my"
    final lastDotIndex = fileName.lastIndexOf('.');
    final tempFileName = lastDotIndex > 0
        ? fileName.substring(0, lastDotIndex)
        : fileName;

    var name = '';
    var author = '';

    // 1. 尝试使用用户自定义脚本解析（对应原项目 Line 341-359）
    final userScript = AppConfig.instance.bookImportFileName;
    if (userScript != null && userScript.isNotEmpty) {
      try {
        // 在用户脚本后添加捕获author、name的代码
        // 只要脚本中author、name有值就会被捕获
        final jsCode =
            '$userScript\nJSON.stringify({author: author, name: name})';

        // 创建 JS 引擎并执行脚本（对应原项目 RhinoScriptEngine.eval）
        // 必须用 finally 释放：脚本抛错（如结果非 JSON）时若只靠成功路径的
        // dispose，原生 QuickJS runtime 会持续泄漏，iOS 上被 Jetsam 杀进程
        // 表现为拖入某些文件就闪退。
        final manager = await JsEngineManager.create();
        try {
          final engine = manager.createEngine('bookImport');

          // 注入 src 变量（文件名）
          engine.evaluate('var src = ${jsonEncode(tempFileName)};');

          // 执行脚本
          final result = engine.evaluate(jsCode);

          // 解析 JSON 结果（对应原项目 GSON.fromJsonObject）
          final jsonResult = jsonDecode(result.stringResult);

          if (jsonResult is Map<String, dynamic>) {
            name = jsonResult['name'] ?? '';
            author = jsonResult['author'] ?? '';

            // 如果 author 长度等于 tempFileName 长度，说明没有提取到有效作者
            if (author.length == tempFileName.length) {
              author = '';
            }
          }
        } finally {
          await manager.dispose();
        }
      } catch (e) {
        AppLog().put('执行导入文件名规则出错', error: e);
        // 脚本执行失败，继续尝试正则匹配
        name = '';
        author = '';
      }
    }

    // 2. 如果书名为空，使用正则表达式匹配（对应原项目 Line 360-373）
    if (name.isEmpty) {
      // 定义书名作者匹配模式（对应原项目 Line 70-75）
      final patterns = [
        RegExp(r'(.*?)《([^《》]+)》.*?作者：(.*)'), // 《书名》作者：作者
        RegExp(r'(.*?)《([^《》]+)》(.*)'), // 《书名》其他
        RegExp(r'(^)(.+) 作者：(.+)$'), // 书名 作者：作者
        RegExp(r'(^)(.+) by (.+)$'), // 书名 by 作者
      ];

      for (final pattern in patterns) {
        final match = pattern.firstMatch(tempFileName);
        if (match != null) {
          // 提取书名（group 2）
          name = match.group(2) ?? '';

          // 提取作者（group 1 + group 3）
          final group1 = match.group(1) ?? '';
          final group3 = match.group(3) ?? '';
          author = _formatBookAuthor(group1 + group3);

          return (name, author);
        }
      }

      // 如果没有匹配到模式，使用默认格式化（对应原项目 Line 370-372）
      name = _formatBookName(tempFileName);
      // 对齐原项目: tempFileName.replace(name, "") 替换所有出现
      final remainingText = tempFileName.replaceAll(name, '');
      author = _formatBookAuthor(remainingText);

      // 如果作者长度等于原文长度，说明没有提取到有效作者
      // 对齐原项目: takeIf { it.length != tempFileName.length } ?: ""
      if (author.length == tempFileName.length) {
        author = '';
      }
    }

    return (name, author);
  }

  /// 格式化书名（对应原项目 BookHelp.formatBookName Line 477-481）
  static String _formatBookName(String name) {
    // 移除作者相关信息（对应原项目 AppPattern.nameRegex）
    // Regex("\\s+作\\s*者.*|\\s+\\S+\\s+著")
    final nameRegex = RegExp(r'\s+作\s*者.*|\s+\S+\s+著');
    return name.replaceAll(nameRegex, '').trim();
  }

  /// 格式化作者（对应原项目 BookHelp.formatBookAuthor Line 486-490）
  static String _formatBookAuthor(String author) {
    // 移除"作者："前缀和"著"后缀（对应原项目 AppPattern.authorRegex）
    // Regex("^\\s*作\\s*者[:：\\s]+|\\s+著")
    final authorRegex = RegExp(r'^\s*作\s*者[:：\s]+|\s+著');
    return author.replaceAll(authorRegex, '').trim();
  }

  /// 获取最小排序值（对应原项目 Line 249: appDb.bookDao.minOrder）
  static Future<int> _getMinOrder() async {
    final books = await appDb.bookDao.all;
    if (books.isEmpty) {
      return 0;
    }
    return books.map((b) => b.order).reduce((a, b) => a < b ? a : b) - 1;
  }

  /// 更新书籍信息（封面、简介、字数等）（对应原项目 Line 363-393: upBookInfo）
  static Future<void> upBookInfo(Book book) async {
    try {
      final extension = book.bookUrl.split('.').last.toLowerCase();

      switch (extension) {
        case 'epub':
          await EpubFile.parseUpBookInfo(book);
          break;
        case 'pdf':
          await PdfFile.parseUpBookInfo(book);
          break;
        case 'mobi':
        case 'azw':
        case 'azw3':
          final mobiFile = MobiFile(book);
          await mobiFile.upBookInfo(book);
          break;
        case 'umd':
          final umdFile = UmdFile(book);
          await umdFile.upBookInfo(book);
          break;
        default:
          // TXT 格式不需要额外解析
          break;
      }
    } catch (e) {
      // 更新书籍信息失败
    }
  }

  /// 删除书籍（对应原项目 Line 377-392: deleteBook）
  static Future<void> _deleteBook(Book book, bool deleteFile) async {
    try {
      // 1. 清除缓存（对应原项目 BookHelp.clearCache(book)）
      await BookHelp.clearCacheByBook(book);

      // 2. 删除封面文件（对应原项目 Line 380-382）
      if (book.coverUrl != null && book.coverUrl!.isNotEmpty) {
        try {
          final coverFile = File(book.coverUrl!);
          if (await coverFile.exists()) {
            await coverFile.delete();
          }
        } catch (e) {
          // 删除封面文件失败
        }
      }

      // 3. 删除原始文件（如果指定）（对应原项目 Line 383-390）
      if (deleteFile) {
        try {
          final file = File(book.bookUrl);
          if (await file.exists()) {
            await file.delete();
          }
        } catch (e) {
          // 删除文件失败
        }
      }
    } catch (e) {
      // 删除书籍失败
    }
  }

  /// 公开删除书籍方法（供外部调用）
  static Future<void> deleteBook(Book book, {bool deleteFile = false}) async {
    await _deleteBook(book, deleteFile);
  }

  /// 在线文件导入（对应原项目 Line 220-226: importFileOnLine）
  ///
  /// 下载在线的文件并自动导入到阅读（txt umd epub）
  /// [str] URL 或 DataURL
  /// [fileName] 保存的文件名
  /// [source] 书源（可选）
  static Future<Book> importFileOnLine(
    String str,
    String fileName, {
    dynamic source,
  }) async {
    final filePath = await saveBookFileOnLine(str, fileName, source: source);
    return importFile(filePath);
  }

  /// 下载在线文件并保存（对应原项目 Line 397-419: saveBookFile）
  ///
  /// [str] URL 或 DataURL
  /// [fileName] 保存的文件名
  /// [source] 书源（可选）
  static Future<String> saveBookFileOnLine(
    String str,
    String fileName, {
    dynamic source,
  }) async {
    // saveBookFile 内部已处理 defaultBookTreeUri 配置和默认路径回退，
    // 此处无需重复检查。

    Stream<List<int>> inputStream;

    if (_isAbsUrl(str)) {
      // HTTP/HTTPS URL：使用 AnalyzeUrl 下载（对应原项目 Line 405-408）
      final analyzeUrl = AnalyzeUrl(mUrl: str, source: source, callTimeout: 0);
      final bytes = await analyzeUrl.getByteArrayAwait();
      inputStream = Stream.value(bytes);
    } else if (_isDataUrl(str)) {
      // Data URL：Base64 解码（对应原项目 Line 410-414）
      final base64Str = str.substring(str.indexOf('base64,') + 7);
      final bytes = base64Decode(base64Str);
      inputStream = Stream.value(bytes);
    } else {
      throw Exception(AppI18n.t('online_import_support'));
    }

    return saveBookFile(inputStream, fileName);
  }

  /// 检查是否为绝对 URL（对应原项目 StringExtensions.isAbsUrl Line 36-39）
  ///
  /// 注意 http/https 前缀判断是**大小写不敏感**的（`startsWith("http://", true)`）。
  static bool _isAbsUrl(String str) => str.isAbsUrl();

  /// 检查是否为 Data URL（对应原项目 StringExtensions.isDataUrl Line 41-44）
  ///
  /// 原项目要求 `^data:.*?;base64,`，不是只匹配 `data:` 前缀——否则下面的
  /// `indexOf('base64,')` 会返回 -1 而切错字节。
  static bool _isDataUrl(String str) => str.isDataUrl();

  /// 从WebDAV下载远程书籍并更新Book（对应原项目 Line 478-516: downloadRemoteBook）
  ///
  /// 返回是否下载成功
  static Future<bool> downloadRemoteBook(Book localBook) async {
    var webDavUrl = _getRemoteUrl(localBook);
    // 对应原项目 LocalBook.kt:646-649：
    //   val webDavUrl = localBook.getRemoteUrl()?.takeIf(String::isNotBlank)
    //   if (webDavUrl == null && !AppConfig.webDavBookAutoRestore) return false
    // 带 webDav:: 地址的书是用户明确指定的数据源，不论开关都恢复；
    // 没有地址时，只有开启「恢复缺失的本地书」才去默认 books 目录按名找。
    if ((webDavUrl == null || webDavUrl.isEmpty) &&
        !AppConfig.instance.webDavBookAutoRestore) {
      return false;
    }
    if (webDavUrl != null && webDavUrl.isEmpty) webDavUrl = null;

    try {
      // 检查默认书籍保存位置
      final defaultBookTreeUri = AppConfig.instance.prefs.getString(
        'defaultBookTreeUri',
      );
      if (defaultBookTreeUri == null || defaultBookTreeUri.isEmpty) {
        throw Exception(AppI18n.t('no_books_dir'));
      }

      // 获取 WebDAV 管理器（对应原项目 Line 485-489）
      final bookWebDav = AppWebDav().defaultBookWebDav;
      if (bookWebDav == null) {
        throw Exception(AppI18n.t('webdav_not_initialized'));
      }

      // 没有明确远程地址：列默认 books 目录按文件名精确匹配
      // （对应上游 getRemoteBookList + findExactRemoteBook）。
      // 压缩包书籍用 archiveName，其余用 originName，与上游一致。
      var saveFileName = localBook.originName;
      if (webDavUrl == null) {
        saveFileName = localBook.isArchive
            ? localBook.archiveName
            : localBook.originName;
        final remoteBooks = await bookWebDav
            .getRemoteBookList(bookWebDav.rootBookUrl)
            .timeout(const Duration(seconds: 8));
        final matched = findExactRemoteBook(remoteBooks, saveFileName);
        if (matched == null) {
          AppLog().put('WebDAV 书库中没有同名文件: $saveFileName');
          return false;
        }
        webDavUrl = webDavBookFileUrl(
          bookWebDav.rootBookUrl,
          matched.filename,
        );
      }

      // 下载文件（对应原项目 Line 491-493）
      final remoteBook = RemoteBook(
        filename: saveFileName,
        path: webDavUrl,
        size: 0,
        lastModify: 0,
      );
      final localPath = await bookWebDav.downloadRemoteBook(remoteBook);

      if (_isArchive(localBook.originName)) {
        // 压缩包：解压后导入（对应原项目 Line 495-501）
        final newBooks = await importArchiveFile(
          localPath,
          localBook.originName,
          (name) => name.contains(localBook.originName),
        );
        if (newBooks.isNotEmpty) {
          final newBook = newBooks.first;
          localBook.origin = newBook.origin;
          localBook.bookUrl = newBook.bookUrl;
        }
      } else {
        // txt epub pdf umd：直接更新 bookUrl（对应原项目 Line 503-506）
        localBook.bookUrl = localPath;
        await localBook.save();
      }

      return true;
    } catch (e) {
      AppLog().put('自动下载webDav书籍失败', error: e);
      return false;
    }
  }

  /// 获取书籍的远程 URL（对应原项目 Book.getRemoteUrl）
  static String? _getRemoteUrl(Book book) {
    if (book.origin.startsWith(BookType.webDavTag)) {
      return book.origin.substring(BookType.webDavTag.length);
    }
    return null;
  }

  /// 合并在线书籍信息（对应原项目 Line 466-475: mergeBook）
  ///
  /// 文件类书源 合并在线书籍信息 在线 > 本地
  static Future<Book> mergeBook(Book localBook, Book? onLineBook) async {
    if (onLineBook == null) return localBook;

    localBook.name = onLineBook.name.isNotEmpty
        ? onLineBook.name
        : localBook.name;
    localBook.author = onLineBook.author.isNotEmpty
        ? onLineBook.author
        : localBook.author;
    localBook.coverUrl = onLineBook.coverUrl;
    localBook.intro = (onLineBook.intro == null || onLineBook.intro!.isEmpty)
        ? localBook.intro
        : onLineBook.intro;
    await localBook.save();
    return localBook;
  }

  /// 导入压缩包内的书籍（对应原项目 Line 274-294: importArchiveFile）
  ///
  /// [archiveFileUri] 压缩包文件路径
  /// [saveFileName] 保存的文件名（可选）
  /// [filter] 文件名过滤函数（可选）
  static Future<List<Book>> importArchiveFile(
    String archiveFileUri, [
    String? saveFileName,
    bool Function(String)? filter,
  ]) async {
    final archiveFileDoc = File(archiveFileUri);
    final archiveFileName = path.basename(archiveFileUri);

    // 解压文件（对应原项目 ArchiveUtils.deCompress）
    final files = await ArchiveUtils.deCompress(archiveFileDoc, filter: filter);

    if (files.isEmpty) {
      throw Exception(AppI18n.t('unsupported_archive_or_empty'));
    }

    final books = <Book>[];
    for (final extractedFile in files) {
      // 保存解压的文件（对应原项目 Line 285）
      final inputStream = File(extractedFile.path).openRead();
      final uri = await saveBookFile(
        inputStream,
        saveFileName ?? path.basename(extractedFile.path),
      );

      // 导入文件（对应原项目 Line 286）
      final book = await importFile(uri);

      // 附加压缩包名称 以便解压文件被删后再解压（对应原项目 Line 288-289）
      book.origin = '${BookType.localTag}::$archiveFileName';
      book.addType([BookType.archive]);
      await book.save();

      books.add(book);
    }

    return books;
  }

  /// 检查是否为压缩包格式（对应原项目 ArchiveUtils.isArchive）
  static bool _isArchive(String fileName) {
    return ArchiveUtils.isArchive(fileName);
  }

  /// 获取书籍输入流（对应原项目 LocalBook.getBookInputStream Line 77-102）
  ///
  /// 获取书籍文件的输入流，支持回退逻辑：
  /// 1. 本地文件 → 2. 压缩包重新导入 → 3. WebDAV 下载
  ///
  /// [book] 书籍对象
  /// 返回：文件输入流
  /// 异常：文件不存在时抛出 FileSystemException
  static Future<Stream<List<int>>> getBookInputStream(Book book) async {
    final uri = await book.getLocalUri();
    Stream<List<int>>? inputStream;

    // 1. 尝试从本地 URI 读取文件流（对应原项目 uri.inputStream(appCtx).getOrNull()）
    try {
      final file = File.fromUri(uri);
      if (await file.exists()) {
        inputStream = file.openRead();
      }
    } catch (e) {
      // URI 无法转换为文件，继续尝试其他方式
    }

    // 2. 本地文件读取失败，尝试回退逻辑（对应原项目 Line 82-93）
    if (inputStream == null) {
      book.removeLocalUriCache();
      final localArchiveUri = await book.getArchiveUri();
      final webDavUrl = book.getRemoteUrl();

      if (localArchiveUri != null) {
        // 压缩包重新导入（对应原项目 importArchiveFile）
        final newBooks = await importArchiveFile(
          localArchiveUri.toString(),
          book.originName,
          (name) => name.contains(book.originName),
        );
        if (newBooks.isNotEmpty) {
          // 递归获取新书籍的输入流
          return getBookInputStream(newBooks.first);
        }
      } else if (shouldRestoreFromWebDav(
            autoRestoreEnabled: AppConfig.instance.webDavBookAutoRestore,
            hasRemoteUrl: webDavUrl != null,
            localFileMissing: true,
          ) &&
          await downloadRemoteBook(book)) {
        // WebDAV 下载后递归获取输入流。先确认文件真的落盘再递归：
        // 自动恢复开启后没有 webDav:: 地址的书也会走这里，若下载被判成功
        // 却没写出文件，无限递归会把阅读器卡死。
        if (await File(book.bookUrl).exists()) {
          return getBookInputStream(book);
        }
      }
    }

    // 3. 成功获取输入流则返回
    if (inputStream != null) {
      return inputStream;
    }

    // 4. 所有方式均失败，抛出异常（对应原项目 throw FileNotFoundException）
    book.removeLocalUriCache();
    throw FileSystemException(
      I18nFmt.fileNotExistsPath(uri.path),
    );
  }

  /// 获取封面缓存路径（对应原项目 LocalBook.getCoverPath Line 205-215）
  ///
  /// 使用 bookUrl 的 MD5（16位）作为文件名，存储在 covers 目录下
  ///
  /// [book] 书籍对象
  /// 返回：封面文件路径
  static Future<String> getCoverPath(Book book) async {
    return _getCoverPathByUrl(book.bookUrl);
  }

  /// 通过 bookUrl 获取封面缓存路径（对应原项目 private fun getCoverPath(bookUrl: String)）
  ///
  /// [bookUrl] 书籍 URL
  /// 返回：封面文件路径
  static Future<String> _getCoverPathByUrl(String bookUrl) async {
    // 1. 获取外部存储目录（对应原项目 appCtx.externalFiles）
    final externalDir = await getExternalStorageDirectory();
    if (externalDir == null) {
      // 降级方案：使用应用文档目录
      final docDir = await getApplicationDocumentsDirectory();
      return FileUtils.getPath(docDir.path, [
        'covers',
        '${MD5Utils.md5Encode16(bookUrl)}.jpg',
      ]);
    }

    // 2. 构建封面路径（对应原项目 FileUtils.getPath）
    return FileUtils.getPath(externalDir.path, [
      'covers',
      '${MD5Utils.md5Encode16(bookUrl)}.jpg',
    ]);
  }
}

/// 本地书籍状态
class LocalBookState {
  /// 正在导入的文件列表
  final List<String> importingFiles;

  /// 导入成功的书籍
  final List<Book> importedBooks;

  /// 导入失败的文件
  final Map<String, String> failedFiles; // 文件路径 -> 错误信息

  /// 是否正在导入
  final bool isImporting;

  /// 总文件数
  final int totalFiles;

  /// 已完成数
  final int completedFiles;

  /// 错误信息
  final String? error;

  const LocalBookState({
    this.importingFiles = const [],
    this.importedBooks = const [],
    this.failedFiles = const {},
    this.isImporting = false,
    this.totalFiles = 0,
    this.completedFiles = 0,
    this.error,
  });

  LocalBookState copyWith({
    List<String>? importingFiles,
    List<Book>? importedBooks,
    Map<String, String>? failedFiles,
    bool? isImporting,
    int? totalFiles,
    int? completedFiles,
    String? error,
  }) {
    return LocalBookState(
      importingFiles: importingFiles ?? this.importingFiles,
      importedBooks: importedBooks ?? this.importedBooks,
      failedFiles: failedFiles ?? this.failedFiles,
      isImporting: isImporting ?? this.isImporting,
      totalFiles: totalFiles ?? this.totalFiles,
      completedFiles: completedFiles ?? this.completedFiles,
      error: error,
    );
  }

  /// 获取进度百分比
  double get progressPercent {
    if (totalFiles == 0) return 0.0;
    return completedFiles / totalFiles * 100;
  }
}

/// 本地书籍Notifier
@Riverpod(keepAlive: true)
class LocalBookNotifier extends _$LocalBookNotifier {
  @override
  LocalBookState build() => const LocalBookState();

  /// 导入单个文件
  Future<Book?> importFile(String filePath) async {
    if (!await File(filePath).exists()) {
      state = state.copyWith(
        error: I18nFmt.fileNotExists(filePath),
      );
      return null;
    }

    try {
      final extension = path.extension(filePath).toLowerCase();

      // 根据文件类型创建书籍
      Book book;
      switch (extension) {
        case '.txt':
          book = await _importTxtFile(filePath);
          break;
        case '.epub':
          book = await _importEpubFile(filePath);
          break;
        case '.pdf':
          book = await _importPdfFile(filePath);
          break;
        case '.mobi':
          book = await _importMobiFile(filePath);
          break;
        case '.umd':
          book = await _importUmdFile(filePath);
          break;
        default:
          throw Exception(
            I18nFmt.unsupportedFileFormat(extension),
          );
      }

      return book;
    } catch (e) {
      state = state.copyWith(
        failedFiles: {...state.failedFiles, filePath: e.toString()},
      );
      return null;
    }
  }

  /// 批量导入文件
  Future<void> importFiles(List<String> filePaths) async {
    if (filePaths.isEmpty) return;

    state = state.copyWith(
      isImporting: true,
      totalFiles: filePaths.length,
      completedFiles: 0,
      importingFiles: filePaths,
      importedBooks: [],
      failedFiles: {},
    );

    final importedBooks = <Book>[];

    for (int i = 0; i < filePaths.length; i++) {
      final filePath = filePaths[i];

      try {
        final book = await importFile(filePath);
        if (book != null) {
          importedBooks.add(book);
        }

        state = state.copyWith(completedFiles: i + 1);
      } catch (e) {
        state = state.copyWith(
          failedFiles: {...state.failedFiles, filePath: e.toString()},
          completedFiles: i + 1,
        );
      }
    }

    state = state.copyWith(
      isImporting: false,
      importedBooks: importedBooks,
      importingFiles: [],
    );

    // 走与 LocalBookUtils.importFile 相同的统一上传入口，避免两处实现分叉。
    unawaited(LocalBookUtils.autoUploadToWebDav(importedBooks));
  }

  /// 导入TXT文件
  Future<Book> _importTxtFile(String filePath) async {
    final fileName = path.basenameWithoutExtension(filePath);

    // 创建临时Book对象用于解析
    final tempBook = Book(bookUrl: filePath, originName: fileName);

    // 使用TextFile解析章节
    final chapters = await TextFile.parseChapterList(tempBook);

    return Book(
      bookUrl: filePath,
      originName: fileName,
      name: fileName,
      author: AppI18n.t('unknown_author'),
      type: BookType.text | BookType.local,
      totalChapterNum: chapters.length,
      durChapterTime: DateTime.now().millisecondsSinceEpoch,
      canUpdate: false,
      wordCount: tempBook.wordCount, // 从解析结果获取字数
    );
  }

  /// 导入EPUB文件
  Future<Book> _importEpubFile(String filePath) async {
    final fileName = path.basenameWithoutExtension(filePath);

    // 创建临时Book对象用于解析元数据
    final tempBook = Book(bookUrl: filePath, originName: fileName);

    // 使用EpubFile解析元数据
    await EpubFile.parseUpBookInfo(tempBook);

    // 解析章节数
    final chapters = await EpubFile.parseChapterList(tempBook);

    return Book(
      bookUrl: filePath,
      originName: fileName,
      name: tempBook.name.isNotEmpty ? tempBook.name : fileName,
      author: tempBook.author.isNotEmpty
          ? tempBook.author
          : AppI18n.t('unknown_author'),
      type: BookType.text | BookType.local,
      coverUrl: tempBook.coverUrl,
      intro: tempBook.intro,
      totalChapterNum: chapters.length,
      durChapterTime: DateTime.now().millisecondsSinceEpoch,
      canUpdate: false,
    );
  }

  /// 导入PDF文件
  Future<Book> _importPdfFile(String filePath) async {
    final fileName = path.basenameWithoutExtension(filePath);

    // 创建临时Book对象用于解析元数据
    final tempBook = Book(bookUrl: filePath, originName: fileName);

    // 使用PdfFile解析元数据和封面（对应原项目 LocalBook.upBookInfo）
    await PdfFile.parseUpBookInfo(tempBook);

    // 解析章节数（页数）
    final chapters = await PdfFile.parseChapterList(tempBook);

    return Book(
      bookUrl: filePath,
      originName: fileName,
      name: tempBook.name.isNotEmpty ? tempBook.name : fileName,
      author: tempBook.author.isNotEmpty
          ? tempBook.author
          : AppI18n.t('unknown_author'),
      type: BookType.image | BookType.local, // PDF作为图片类型处理
      coverUrl: tempBook.coverUrl, // 使用 PdfFile 提取的封面
      intro: tempBook.intro,
      totalChapterNum: chapters.length,
      durChapterTime: DateTime.now().millisecondsSinceEpoch,
      canUpdate: false,
    );
  }

  /// 导入MOBI文件
  Future<Book> _importMobiFile(String filePath) async {
    final fileName = path.basenameWithoutExtension(filePath);

    // 创建临时Book对象用于解析元数据
    final tempBook = Book(bookUrl: filePath, originName: fileName);

    // 使用MobiFile解析元数据和封面（对应原项目 LocalBook.upBookInfo）
    final mobiFile = MobiFile(tempBook);
    await mobiFile.upBookInfo(tempBook);

    // 解析章节数
    final chapters = await mobiFile.getChapterList(tempBook);

    return Book(
      bookUrl: filePath,
      originName: fileName,
      name: tempBook.name.isNotEmpty ? tempBook.name : fileName,
      author: tempBook.author.isNotEmpty
          ? tempBook.author
          : AppI18n.t('unknown_author'),
      type: BookType.text | BookType.local,
      coverUrl: tempBook.coverUrl, // 使用 MobiFile 提取的封面
      intro: tempBook.intro,
      totalChapterNum: chapters.length,
      durChapterTime: DateTime.now().millisecondsSinceEpoch,
      canUpdate: false,
    );
  }

  /// 导入UMD文件
  Future<Book> _importUmdFile(String filePath) async {
    final fileName = path.basenameWithoutExtension(filePath);

    // 创建临时Book对象用于解析元数据
    final tempBook = Book(bookUrl: filePath, originName: fileName);

    // 使用UmdFile解析元数据和封面（对应原项目 LocalBook.upBookInfo）
    final umdFile = UmdFile(tempBook);
    await umdFile.upBookInfo(tempBook);

    // 解析章节数
    final chapters = await umdFile.getChapterList(tempBook);

    return Book(
      bookUrl: filePath,
      originName: fileName,
      name: tempBook.name.isNotEmpty ? tempBook.name : fileName,
      author: tempBook.author.isNotEmpty
          ? tempBook.author
          : AppI18n.t('unknown_author'),
      type: BookType.text | BookType.local,
      coverUrl: tempBook.coverUrl, // 使用 UmdFile 提取的封面
      intro: tempBook.intro,
      totalChapterNum: chapters.length,
      durChapterTime: DateTime.now().millisecondsSinceEpoch,
      canUpdate: false,
    );
  }

  /// 从压缩包导入（完全对齐原项目）
  Future<List<Book>> importFromArchive(String archivePath) async {
    try {
      final archiveFile = File(archivePath);
      if (!archiveFile.existsSync()) {
        state = state.copyWith(error: AppI18n.t('archive_not_exists'));
        return [];
      }

      // 检查是否为支持的压缩格式
      final fileName = path.basename(archivePath).toLowerCase();
      if (!_isArchive(fileName)) {
        state = state.copyWith(error: AppI18n.t('unsupported_archive_format'));
        return [];
      }

      // 创建临时解压目录
      final tempDir = await _getTempExtractDir();

      // 更新状态：开始解压
      state = state.copyWith(importingFiles: [fileName]);

      // 解压文件
      final extractedFiles = await _extractArchive(archiveFile, tempDir.path);

      if (extractedFiles.isEmpty) {
        state = state.copyWith(
          importingFiles: [],
          error: AppI18n.t('no_ebook_in_archive'),
        );
        return [];
      }

      // 导入所有电子书文件
      final archiveFileName = path.basename(archivePath);
      final books = <Book>[];
      for (final filePath in extractedFiles) {
        try {
          final book = await importFile(filePath);
          if (book != null) {
            // 附加压缩包名称 以便解压文件被删后再解压（对应原项目 Line 288-289）
            book.origin = '${BookType.localTag}::$archiveFileName';
            book.addType([BookType.archive]);
            await book.save();
            books.add(book);
          }
        } catch (e) {
          // 导入单个文件失败，继续处理其他文件
        }
      }

      // 更新状态：导入完成
      state = state.copyWith(
        importingFiles: [],
        importedBooks: [...state.importedBooks, ...books],
      );

      return books;
    } catch (e) {
      state = state.copyWith(
        importingFiles: [],
        error: I18nFmt.importFromArchiveFailed(e),
      );
      return [];
    }
  }

  /// 检查是否为支持的压缩格式
  ///
  /// 当前支持：ZIP, TAR, TAR.GZ/TGZ
  /// 暂不支持：RAR, 7Z（pub.dev 上没有成熟的解码库）
  bool _isArchive(String fileName) {
    final supportedExtensions = [
      '.zip', // ✅ 完全支持
      '.tar', // ✅ 完全支持
      '.tar.gz', // ✅ 完全支持
      '.tgz', // ✅ 完全支持（TAR.GZ别名）
      // '.rar',   // ❌ pub.dev上没有成熟的RAR解码库
      // '.7z',    // ❌ pub.dev上没有成熟的7Z解码库
    ];

    return supportedExtensions.any((ext) => fileName.endsWith(ext));
  }

  /// 获取临时解压目录
  Future<Directory> _getTempExtractDir() async {
    // 使用系统临时目录
    final tempDir = Directory.systemTemp;
    final extractDir = Directory(
      '${tempDir.path}/legado_archive_${DateTime.now().millisecondsSinceEpoch}',
    );

    if (!await extractDir.exists()) {
      await extractDir.create(recursive: true);
    }

    return extractDir;
  }

  /// 解压压缩包
  Future<List<String>> _extractArchive(
    File archiveFile,
    String extractPath,
  ) async {
    final extractedFiles = <String>[];
    final fileName = path.basename(archiveFile.path).toLowerCase();

    try {
      // 读取压缩文件
      final bytes = await archiveFile.readAsBytes();

      // 根据格式选择解码器
      Archive? archive;

      if (fileName.endsWith('.zip')) {
        // ✅ ZIP格式 - 使用内置ZipDecoder
        archive = ZipDecoder().decodeBytes(bytes);
      } else if (fileName.endsWith('.tar.gz') || fileName.endsWith('.tgz')) {
        // ✅ TAR.GZ格式 - 先GZIP解压，再TAR解压
        final gzipBytes = const GZipDecoder().decodeBytes(bytes);
        archive = TarDecoder().decodeBytes(gzipBytes);
      } else if (fileName.endsWith('.tar')) {
        // ✅ TAR格式 - 直接使用TarDecoder
        archive = TarDecoder().decodeBytes(bytes);
      } else {
        // ❌ RAR/7Z等格式暂不支持（pub.dev上没有成熟的解码库）
        return [];
      }

      if (archive.isEmpty) {
        return [];
      }

      // 解压所有文件
      for (final file in archive.files) {
        if (file.isFile) {
          final filePath = '$extractPath/${file.name}';
          final fileDir = Directory(path.dirname(filePath));

          // 创建目录
          if (!await fileDir.exists()) {
            await fileDir.create(recursive: true);
          }

          // 写入文件
          final outFile = File(filePath);
          await outFile.writeAsBytes(file.content as List<int>);

          // 检查是否为电子书文件
          if (_isEbookFile(filePath)) {
            extractedFiles.add(filePath);
          }
        }
      }

      return extractedFiles;
    } catch (e) {
      rethrow;
    }
  }

  /// 检查是否为电子书文件
  bool _isEbookFile(String filePath) {
    final lowerPath = filePath.toLowerCase();
    return lowerPath.endsWith('.txt') ||
        lowerPath.endsWith('.epub') ||
        lowerPath.endsWith('.pdf') ||
        lowerPath.endsWith('.mobi') ||
        lowerPath.endsWith('.umd');
  }

  /// 清理临时解压目录（完全对齐原项目的清理机制）
  ///
  /// 清理策略：
  /// 1. 删除超过24小时的临时目录
  /// 2. 删除空目录
  /// 3. 保留最近使用的目录（避免影响正在进行的导入）
  Future<void> cleanupTempDirs() async {
    try {
      final tempDir = Directory.systemTemp;

      // 查找所有 legado_archive_ 开头的目录
      final entities = await tempDir.list().toList();
      final legadoDirs = entities.where((e) {
        return e is Directory &&
            path.basename(e.path).startsWith('legado_archive_');
      }).cast<Directory>();

      if (legadoDirs.isEmpty) {
        return;
      }

      final now = DateTime.now();

      for (final dir in legadoDirs) {
        try {
          // 获取目录的最后修改时间
          final stat = await dir.stat();
          final lastModified = stat.modified;
          final age = now.difference(lastModified);

          // 清理条件：
          // 1. 超过24小时
          // 2. 或者目录为空
          final isEmpty = await _isDirectoryEmpty(dir);
          final isOld = age.inHours >= 24;

          if (isOld || isEmpty) {
            await dir.delete(recursive: true);
          }
        } catch (e) {
          // 清理单个目录失败，继续处理其他目录
        }
      }
    } catch (e) {
      // 清理临时目录失败
    }
  }

  /// 检查目录是否为空
  Future<bool> _isDirectoryEmpty(Directory dir) async {
    try {
      final entities = await dir.list().toList();
      return entities.isEmpty;
    } catch (e) {
      return false;
    }
  }

  /// 立即清理所有临时目录（危险操作，谨慎使用）
  ///
  /// 注意：这会删除所有临时目录，包括正在使用的
  /// 建议在应用启动时或用户手动触发时使用
  Future<void> cleanupAllTempDirs() async {
    try {
      final tempDir = Directory.systemTemp;

      // 查找所有 legado_archive_ 开头的目录
      final entities = await tempDir.list().toList();
      final legadoDirs = entities.where((e) {
        return e is Directory &&
            path.basename(e.path).startsWith('legado_archive_');
      }).cast<Directory>();

      if (legadoDirs.isEmpty) {
        return;
      }

      for (final dir in legadoDirs) {
        try {
          await dir.delete(recursive: true);
        } catch (e) {
          // 清理单个目录失败
        }
      }
    } catch (e) {
      // 清理所有临时目录失败
    }
  }

  /// 获取临时目录统计信息
  Future<Map<String, dynamic>> getTempDirStats() async {
    try {
      final tempDir = Directory.systemTemp;

      // 查找所有 legado_archive_ 开头的目录
      final entities = await tempDir.list().toList();
      final legadoDirs = entities.where((e) {
        return e is Directory &&
            path.basename(e.path).startsWith('legado_archive_');
      }).cast<Directory>();

      int totalCount = legadoDirs.length;
      int totalSize = 0;
      int emptyCount = 0;
      int oldCount = 0;

      final now = DateTime.now();

      for (final dir in legadoDirs) {
        try {
          // 检查是否为空
          final isEmpty = await _isDirectoryEmpty(dir);
          if (isEmpty) {
            emptyCount++;
          }

          // 检查年龄
          final stat = await dir.stat();
          final age = now.difference(stat.modified);
          if (age.inHours >= 24) {
            oldCount++;
          }

          // 计算目录大小
          final size = await _getDirectorySize(dir);
          totalSize += size;
        } catch (e) {
          // 忽略错误
        }
      }

      return {
        'totalCount': totalCount,
        'emptyCount': emptyCount,
        'oldCount': oldCount,
        'totalSizeBytes': totalSize,
        'totalSizeMB': (totalSize / (1024 * 1024)).toStringAsFixed(2),
      };
    } catch (e) {
      return {
        'totalCount': 0,
        'emptyCount': 0,
        'oldCount': 0,
        'totalSizeBytes': 0,
        'totalSizeMB': '0.00',
      };
    }
  }

  /// 递归计算目录大小
  Future<int> _getDirectorySize(Directory dir) async {
    int totalSize = 0;

    try {
      await for (final entity in dir.list(recursive: true)) {
        if (entity is File) {
          try {
            final stat = await entity.stat();
            totalSize += stat.size;
          } catch (e) {
            // 忽略无法访问的文件
          }
        }
      }
    } catch (e) {
      // 忽略错误
    }

    return totalSize;
  }

  /// 清除状态
  void clear() {
    state = const LocalBookState();
  }
}
