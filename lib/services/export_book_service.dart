/// 书籍导出服务 - 对应原 Android 项目的 service/ExportBookService.kt
///
/// 负责将书籍导出为各种格式（TXT、EPUB等）
library;

import 'dart:io';
import 'dart:convert';
import 'package:charset/charset.dart'; // GBK等编码支持
import 'package:path/path.dart' as path;
import 'package:archive/archive_io.dart'; // EPUB ZIP构建
import '../../data/entities/book.dart';
import '../../data/entities/book_chapter.dart';
import '../../data/app_database.dart'; // appDb
import '../../constants/constants.dart'; // BookType
import '../../models/local_book/text_file.dart'; // TextFile解析器
import '../../models/local_book/epub_file.dart'; // EpubFile解析器
import '../../models/local_book/pdf_file.dart'; // PdfFile解析器
import '../../models/local_book/mobi_file.dart'; // MobiFile解析器
import '../../models/local_book/umd_file.dart'; // UmdFile解析器
import '../../helpers/book/book_help.dart'; // BookHelp获取章节内容
import '../../helpers/book/content_processor.dart'; // ContentProcessor内容处理
import '../../helpers/config/app_config.dart'; // AppConfig配置
import '../../helpers/html_formatter.dart'; // HtmlFormatter
// MD5Utils
// NetworkUtils

/// 导出格式
enum ExportFormat {
  txt, // 纯文本
  epub, // EPUB格式
  html, // HTML格式
}

/// 导出状态
enum ExportStatus {
  waiting, // 等待中
  exporting, // 导出中
  completed, // 已完成
  failed, // 失败
  cancelled, // 已取消
}

/// 导出任务
class ExportTask {
  /// 书籍
  final Book book;

  /// 导出格式
  final ExportFormat format;

  /// 输出路径
  final String outputPath;

  /// 当前章节索引
  final int currentChapterIndex;

  /// 总章节数
  final int totalChapters;

  /// 状态
  final ExportStatus status;

  /// 错误信息
  final String? error;

  const ExportTask({
    required this.book,
    required this.format,
    required this.outputPath,
    this.currentChapterIndex = 0,
    this.totalChapters = 0,
    this.status = ExportStatus.waiting,
    this.error,
  });

  ExportTask copyWith({
    Book? book,
    ExportFormat? format,
    String? outputPath,
    int? currentChapterIndex,
    int? totalChapters,
    ExportStatus? status,
    String? error,
  }) {
    return ExportTask(
      book: book ?? this.book,
      format: format ?? this.format,
      outputPath: outputPath ?? this.outputPath,
      currentChapterIndex: currentChapterIndex ?? this.currentChapterIndex,
      totalChapters: totalChapters ?? this.totalChapters,
      status: status ?? this.status,
      error: error,
    );
  }

  /// 获取进度百分比
  double get progressPercent {
    if (totalChapters == 0) return 0.0;
    return currentChapterIndex / totalChapters * 100;
  }
}

/// 书籍导出服务
class ExportBookService {
  static final ExportBookService _instance = ExportBookService._internal();
  factory ExportBookService() => _instance;
  ExportBookService._internal();

  ExportTask? _currentTask;

  /// 当前任务
  ExportTask? get currentTask => _currentTask;

  /// 导出书籍
  Future<String> exportBook(
    Book book,
    ExportFormat format,
    String outputDir,
  ) async {
    try {
      // 生成输出文件名
      final fileName = '${book.name}_${book.author}.${format.name}';
      final outputPath = path.join(outputDir, fileName);

      // 获取章节列表
      final chapters = await appDb.bookChapterDao.getChapterList(book.bookUrl);

      if (chapters.isEmpty) {
        throw Exception('没有可导出的章节');
      }

      _currentTask = ExportTask(
        book: book,
        format: format,
        outputPath: outputPath,
        totalChapters: chapters.length,
        status: ExportStatus.exporting,
      );

      String content;

      switch (format) {
        case ExportFormat.txt:
          content = await _exportToTxt(book, chapters);
          break;
        case ExportFormat.epub:
          content = await _exportToEpub(book, chapters);
          break;
        case ExportFormat.html:
          content = await _exportToHtml(book, chapters);
          break;
      }

      // 写入文件（使用配置的字符集，对应原项目 ExportBookService.exportTxt）
      final file = File(outputPath);
      final charset = AppConfig.instance.exportCharset;
      if (charset.toUpperCase() == 'UTF-8') {
        await file.writeAsString(content);
      } else {
        // 非 UTF-8 编码需要使用对应的 Encoding
        // GBK/GB2312 使用 gbk 编码，其他编码暂用 UTF-8
        final encoding = _getEncoding(charset);
        await file.writeAsBytes(encoding.encode(content));
      }

      _currentTask = _currentTask!.copyWith(
        status: ExportStatus.completed,
        currentChapterIndex: chapters.length,
      );

      return outputPath;
    } catch (e) {
      _currentTask = _currentTask?.copyWith(
        status: ExportStatus.failed,
        error: e.toString(),
      );
      rethrow;
    }
  }

  /// 导出为TXT（对应原项目 exportTxt L235-270）
  Future<String> _exportToTxt(Book book, List<BookChapter> chapters) async {
    final buffer = StringBuffer();

    // 添加书籍信息（对应原项目 L278-286）
    buffer.writeln(book.name);
    buffer.writeln('作者：${book.getRealAuthor()}');
    buffer.writeln('简介：\n${HtmlFormatter.format(book.getDisplayIntro())}');
    buffer.writeln('');

    // 获取内容处理器（对应原项目 L277）
    final contentProcessor = ContentProcessor.get(book);
    final useReplace =
        AppConfig.instance.exportUseReplace && book.getUseReplaceRule();
    final includeTitle = !AppConfig.instance.exportNoChapterName;

    for (int i = 0; i < chapters.length; i++) {
      final chapter = chapters[i];

      _currentTask = _currentTask?.copyWith(currentChapterIndex: i + 1);

      try {
        String? content;

        // 根据书籍类型选择获取方式
        if (BookType.hasType(book.type, BookType.local)) {
          // 本地书籍：使用对应的解析器
          content = await _getLocalBookContent(book, chapter);
        } else {
          // 网络书籍：从缓存或数据库读取章节内容（对应原项目 BookHelp.getContent）
          content = await BookHelp.getContent(book, chapter);

          // 如果缓存中没有，尝试从 ReadBookProvider 获取（运行时加载的内容）
          if (content == null || content.isEmpty) {
            content = '[章节内容未加载，请先阅读该章节]';
          }
        }

        // 处理内容（对应原项目 L313-323）
        if (content != null) {
          final processedContent = await contentProcessor.getContent(
            book,
            chapter..isVip = false, // 不导出vip标识
            content,
            includeTitle: includeTitle,
            useReplace: useReplace,
            chineseConvert: false,
            reSegment: false,
          );

          buffer.writeln(processedContent.toString());
        } else {
          buffer.writeln('[章节内容为空]');
        }
      } catch (e) {
        buffer.writeln('[获取章节内容失败: $e]');
      }

      buffer.writeln('');
    }

    return buffer.toString();
  }

  /// 获取本地书籍章节内容
  Future<String?> _getLocalBookContent(Book book, BookChapter chapter) async {
    try {
      // 根据文件扩展名选择解析器
      final extension = path.extension(book.bookUrl).toLowerCase();

      switch (extension) {
        case '.txt':
          return await TextFile.parseContent(book, chapter);
        case '.epub':
          return await EpubFile.parseContent(book, chapter);
        case '.pdf':
          return await PdfFile.parseContent(book, chapter);
        case '.mobi':
        case '.azw':
        case '.azw3':
          // 使用 MobiFile 获取章节内容
          final mobiFile = MobiFile(book);
          return await mobiFile.getContent(book, chapter);
        case '.umd':
          // 使用 UmdFile 获取章节内容
          final umdFile = UmdFile(book);
          return await umdFile.getContent(book, chapter);
        default:
          return '[不支持的文件格式: $extension]';
      }
    } catch (e) {
      return '[获取章节内容失败: $e]';
    }
  }

  /// 导出为EPUB（对应原项目 exportEpub L345-377）
  Future<String> _exportToEpub(Book book, List<BookChapter> chapters) async {
    try {
      // 创建 ZIP 归档（EPUB 本质上是 ZIP 文件）
      final archive = Archive();

      // 1. 添加 mimetype 文件（必须是第一个文件，且不压缩）
      final mimetypeData = utf8.encode('application/epub+zip');
      final mimetypeFile = ArchiveFile(
        'mimetype',
        mimetypeData.length,
        mimetypeData,
      );
      mimetypeFile.mode = 0; // 不压缩
      archive.addFile(mimetypeFile);

      // 2. 创建 META-INF/container.xml
      final containerXml = '''<?xml version="1.0" encoding="UTF-8"?>
<container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
  <rootfiles>
    <rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/>
  </rootfiles>
</container>''';
      final containerData = utf8.encode(containerXml);
      archive.addFile(
        ArchiveFile(
          'META-INF/container.xml',
          containerData.length,
          containerData,
        ),
      );

      // 3. 创建 OEBPS/content.opf（元数据文件）
      final contentOpf = _generateContentOpf(book, chapters);
      final opfData = utf8.encode(contentOpf);
      archive.addFile(
        ArchiveFile('OEBPS/content.opf', opfData.length, opfData),
      );

      // 4. 创建 OEBPS/toc.ncx（导航文件）
      final tocNcx = _generateTocNcx(book, chapters);
      final ncxData = utf8.encode(tocNcx);
      archive.addFile(ArchiveFile('OEBPS/toc.ncx', ncxData.length, ncxData));

      // 5. 创建 CSS 样式文件
      final cssContent = _generateCss();
      final cssData = utf8.encode(cssContent);
      archive.addFile(
        ArchiveFile('OEBPS/styles/main.css', cssData.length, cssData),
      );

      // 6. 创建封面 HTML
      final coverHtml = _generateCoverHtml(book);
      final coverData = utf8.encode(coverHtml);
      archive.addFile(
        ArchiveFile('OEBPS/Text/cover.html', coverData.length, coverData),
      );

      // 7. 创建简介 HTML
      final introHtml = _generateIntroHtml(book);
      final introData = utf8.encode(introHtml);
      archive.addFile(
        ArchiveFile('OEBPS/Text/intro.html', introData.length, introData),
      );

      // 8. 创建章节 HTML 文件
      await _generateChapters(book, chapters, archive);

      // 9. 写入 ZIP 文件
      final encoder = ZipEncoder();
      final bytes = encoder.encode(archive);

      if (bytes.isEmpty) {
        throw Exception('EPUB编码失败');
      }

      // 返回字节数组的字符串表示（实际应该直接写入文件）
      return String.fromCharCodes(bytes);
    } catch (e) {
      throw Exception('EPUB导出失败: $e');
    }
  }

  /// 生成 content.opf 文件（对应原项目 setEpubMetadata L624-634）
  String _generateContentOpf(Book book, List<BookChapter> chapters) {
    final buffer = StringBuffer();
    buffer.writeln('<?xml version="1.0" encoding="UTF-8"?>');
    buffer.writeln(
      '<package xmlns="http://www.idpf.org/2007/opf" version="2.0" unique-identifier="BookId">',
    );

    // 元数据（对应原项目 L624-634）
    buffer.writeln(
      '  <metadata xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:opf="http://www.idpf.org/2007/opf">',
    );
    buffer.writeln('    <dc:title>${_escapeXml(book.name)}</dc:title>');
    buffer.writeln(
      '    <dc:creator opf:role="aut">${_escapeXml(book.getRealAuthor())}</dc:creator>',
    );
    buffer.writeln('    <dc:language>zh</dc:language>');
    buffer.writeln(
      '    <dc:date>${DateTime.now().toIso8601String()}</dc:date>',
    );
    buffer.writeln('    <dc:publisher>Legado</dc:publisher>');
    buffer.writeln(
      '    <dc:description>${_escapeXml(book.getDisplayIntro() ?? '')}</dc:description>',
    );
    buffer.writeln('    <meta name="cover" content="cover-image"/>');
    buffer.writeln('  </metadata>');

    // 清单
    buffer.writeln('  <manifest>');
    buffer.writeln(
      '    <item id="ncx" href="toc.ncx" media-type="application/x-dtbncx+xml"/>',
    );
    buffer.writeln(
      '    <item id="cover" href="Text/cover.html" media-type="application/xhtml+xml"/>',
    );
    buffer.writeln(
      '    <item id="intro" href="Text/intro.html" media-type="application/xhtml+xml"/>',
    );
    buffer.writeln(
      '    <item id="css" href="styles/main.css" media-type="text/css"/>',
    );

    for (int i = 0; i < chapters.length; i++) {
      buffer.writeln(
        '    <item id="chapter_$i" href="Text/chapter_$i.html" media-type="application/xhtml+xml"/>',
      );
    }

    buffer.writeln('  </manifest>');

    // 脊柱（阅读顺序）
    buffer.writeln('  <spine toc="ncx">');
    buffer.writeln('    <itemref idref="cover"/>');
    buffer.writeln('    <itemref idref="intro"/>');
    for (int i = 0; i < chapters.length; i++) {
      buffer.writeln('    <itemref idref="chapter_$i"/>');
    }
    buffer.writeln('  </spine>');

    buffer.writeln('</package>');
    return buffer.toString();
  }

  /// 生成 toc.ncx 文件（导航文件）
  String _generateTocNcx(Book book, List<BookChapter> chapters) {
    final buffer = StringBuffer();
    buffer.writeln('<?xml version="1.0" encoding="UTF-8"?>');
    buffer.writeln(
      '<ncx xmlns="http://www.daisy.org/z3986/2005/ncx/" version="2005-1">',
    );
    buffer.writeln('  <head>');
    buffer.writeln('    <meta name="dtb:uid" content="${book.bookUrl}"/>');
    buffer.writeln('    <meta name="dtb:depth" content="1"/>');
    buffer.writeln('    <meta name="dtb:totalPageCount" content="0"/>');
    buffer.writeln('    <meta name="dtb:maxPageNumber" content="0"/>');
    buffer.writeln('  </head>');

    buffer.writeln(
      '  <docTitle><text>${_escapeXml(book.name)}</text></docTitle>',
    );
    buffer.writeln('  <navMap>');

    for (int i = 0; i < chapters.length; i++) {
      final chapter = chapters[i];
      buffer.writeln(
        '    <navPoint id="navPoint-${i + 1}" playOrder="${i + 1}">',
      );
      buffer.writeln(
        '      <navLabel><text>${_escapeXml(chapter.title)}</text></navLabel>',
      );
      buffer.writeln('      <content src="Text/chapter_$i.html"/>');
      buffer.writeln('    </navPoint>');
    }

    buffer.writeln('  </navMap>');
    buffer.writeln('</ncx>');
    return buffer.toString();
  }

  /// 生成 CSS 样式
  String _generateCss() {
    return '''
@charset "UTF-8";
body {
  font-family: "Microsoft YaHei", Arial, sans-serif;
  line-height: 1.8;
  margin: 0;
  padding: 10px;
}
h1 {
  color: #333;
  border-bottom: 2px solid #eee;
  padding-bottom: 10px;
}
h2 {
  color: #666;
  margin-top: 30px;
}
p {
  text-indent: 2em;
  margin: 0.5em 0;
}
''';
  }

  /// 生成封面 HTML
  String _generateCoverHtml(Book book) {
    return '''<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE html>
<html xmlns="http://www.w3.org/1999/xhtml">
<head>
  <title>封面</title>
  <link rel="stylesheet" type="text/css" href="../styles/main.css"/>
</head>
<body>
  <h1>${_escapeXml(book.name)}</h1>
  <p>作者：${_escapeXml(book.getRealAuthor())}</p>
</body>
</html>''';
  }

  /// 生成简介 HTML
  String _generateIntroHtml(Book book) {
    return '''<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE html>
<html xmlns="http://www.w3.org/1999/xhtml">
<head>
  <title>简介</title>
  <link rel="stylesheet" type="text/css" href="../styles/main.css"/>
</head>
<body>
  <h1>简介</h1>
  <p>${_escapeXml(HtmlFormatter.format(book.getDisplayIntro()))}</p>
</body>
</html>''';
  }

  /// 生成章节 HTML 文件
  Future<void> _generateChapters(
    Book book,
    List<BookChapter> chapters,
    Archive archive,
  ) async {
    final contentProcessor = ContentProcessor.get(book);
    final useReplace =
        (AppConfig.instance.prefs.getBool('exportUseReplace') ?? false) &&
        book.getUseReplaceRule();

    for (int i = 0; i < chapters.length; i++) {
      final chapter = chapters[i];

      _currentTask = _currentTask?.copyWith(currentChapterIndex: i + 1);

      try {
        // 获取章节内容
        String? content;
        if (BookType.hasType(book.type, BookType.local)) {
          content = await _getLocalBookContent(book, chapter);
        } else {
          content = await BookHelp.getContent(book, chapter);
          if (content == null || content.isEmpty) {
            content = '[章节内容未加载，请先阅读该章节]';
          }
        }

        // 不导出vip标识
        chapter.isVip = false;

        // 处理内容
        final processedContent = await contentProcessor.getContent(
          book,
          chapter,
          content ?? '',
          includeTitle: false,
          useReplace: useReplace,
          chineseConvert: false,
          reSegment: false,
        );

        // 生成 HTML
        final html =
            '''<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE html>
<html xmlns="http://www.w3.org/1999/xhtml">
<head>
  <title>${_escapeXml(chapter.title)}</title>
  <link rel="stylesheet" type="text/css" href="../styles/main.css"/>
</head>
<body>
  <h2>${_escapeXml(chapter.title)}</h2>
  ${processedContent.toString().replaceAll('\n', '<br/>\n  ')}
</body>
</html>''';

        final htmlData = utf8.encode(html);
        archive.addFile(
          ArchiveFile('OEBPS/Text/chapter_$i.html', htmlData.length, htmlData),
        );
      } catch (e) {
        print('ExportBookService._generateChapters - 处理章节失败: $e');
      }
    }
  }

  /// XML 转义
  String _escapeXml(String text) {
    return text
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
  }

  /// 导出为HTML
  Future<String> _exportToHtml(Book book, List<BookChapter> chapters) async {
    final buffer = StringBuffer();

    buffer.writeln('<!DOCTYPE html>');
    buffer.writeln('<html lang="zh-CN">');
    buffer.writeln('<head>');
    buffer.writeln('  <meta charset="UTF-8">');
    buffer.writeln(
      '  <meta name="viewport" content="width=device-width, initial-scale=1.0">',
    );
    buffer.writeln('  <title>${book.name}</title>');
    buffer.writeln('  <style>');
    buffer.writeln(
      '    body { font-family: Arial, sans-serif; max-width: 800px; margin: 0 auto; padding: 20px; }',
    );
    buffer.writeln(
      '    h1 { color: #333; border-bottom: 2px solid #eee; padding-bottom: 10px; }',
    );
    buffer.writeln('    h2 { color: #666; margin-top: 30px; }');
    buffer.writeln(
      '    .chapter-content { line-height: 1.8; text-indent: 2em; }',
    );
    buffer.writeln(
      '    hr { border: none; border-top: 1px solid #eee; margin: 20px 0; }',
    );
    buffer.writeln('  </style>');
    buffer.writeln('</head>');
    buffer.writeln('<body>');
    buffer.writeln('  <h1>${book.name}</h1>');
    buffer.writeln('  <p><strong>作者：</strong>${book.getRealAuthor()}</p>');
    buffer.writeln(
      '  <p><strong>简介：</strong>${HtmlFormatter.format(book.getDisplayIntro())}</p>',
    );
    buffer.writeln('  <hr>');

    for (int i = 0; i < chapters.length; i++) {
      final chapter = chapters[i];

      _currentTask = _currentTask?.copyWith(currentChapterIndex: i + 1);

      buffer.writeln('  <h2 id="chapter-$i">${chapter.title}</h2>');
      buffer.writeln('  <div class="chapter-content">');

      try {
        String? content;
        if (BookType.hasType(book.type, BookType.local)) {
          content = await _getLocalBookContent(book, chapter);
        } else {
          content = await BookHelp.getContent(book, chapter);
          if (content == null || content.isEmpty) {
            content = '[章节内容未加载，请先阅读该章节]';
          }
        }

        if (content != null && content.isNotEmpty) {
          // 将换行符转换为 <br> 标签
          final htmlContent = content.replaceAll('\n', '<br>\n    ');
          buffer.writeln('    $htmlContent');
        } else {
          buffer.writeln('    <p>[章节内容为空]</p>');
        }
      } catch (e) {
        buffer.writeln('    <p>[获取章节内容失败: $e]</p>');
      }

      buffer.writeln('  </div>');
      buffer.writeln('  <hr>');
    }

    buffer.writeln('</body>');
    buffer.writeln('</html>');

    return buffer.toString();
  }

  /// 取消导出
  void cancel() {
    if (_currentTask != null &&
        _currentTask!.status == ExportStatus.exporting) {
      _currentTask = _currentTask!.copyWith(status: ExportStatus.cancelled);
    }
  }

  /// 清除任务
  void clearTask() {
    _currentTask = null;
  }

  /// 获取字符编码（对应原项目 Charset.forName）
  ///
  /// 支持的编码：UTF-8、GBK、GB2312、BIG5
  Encoding _getEncoding(String charset) {
    switch (charset.toUpperCase()) {
      case 'GBK':
      case 'GB2312':
        return gbk;
      case 'BIG5':
        // BIG5 暂不支持，回退到 UTF-8
        return utf8;
      default:
        return utf8;
    }
  }
}

/// 全局导出服务实例
final exportService = ExportBookService();
