/// 书籍导出服务 - 对应原 Android 项目的 service/ExportBookService.kt
///
/// 负责将书籍导出为各种格式（TXT、EPUB等）
library;

import 'dart:io';
import 'dart:isolate';
import 'dart:convert';
import 'dart:typed_data'; // Uint8List

import 'package:path/path.dart' as path;
import 'package:archive/archive_io.dart'; // EPUB ZIP构建

import '../../data/entities/book.dart' hide BookExtensions;
import '../../data/entities/book_chapter.dart';
import '../../data/app_database.dart'; // appDb
import '../../constants/constants.dart'; // BookType, AppLog, AppPattern
import '../../models/local_book/text_file.dart'; // TextFile解析器
import '../../models/local_book/epub_file.dart'; // EpubFile解析器
import '../../models/local_book/pdf_file.dart'; // PdfFile解析器
import '../../models/local_book/mobi_file.dart'; // MobiFile解析器
import '../../models/local_book/umd_file.dart'; // UmdFile解析器
import '../../view_models/local_book.dart'; // LocalBookUtils本地书籍章节刷新
import '../../view_models/read_book.dart'; // ReadBookNotifier
import '../../helpers/book/book_help.dart'; // BookHelp获取章节内容
import '../../helpers/book/book_extensions.dart'; // BookExtensions getExportFileName
import '../../helpers/book/content_processor.dart'; // ContentProcessor内容处理
import '../../helpers/config/app_config.dart'; // AppConfig配置
import '../../helpers/html_formatter.dart'; // HtmlFormatter
import '../../helpers/app_webdav.dart'; // AppWebDav WebDav导出
import '../../utils/md5_utils.dart'; // MD5Utils
import '../../utils/network_utils.dart'; // NetworkUtils
import '../../utils/url_utils.dart'; // UrlUtils
import '../../utils/app_i18n.dart';
import 'export_content_sanitizer.dart';

import 'package:legava/utils/app_charset.dart';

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

/// 导出配置 - 对应原项目 ExportBookService.ExportConfig
class ExportConfig {
  /// 导出路径
  final String path;

  /// 导出类型（txt/epub）
  final String type;

  /// 分割导出时每个 EPUB 包含的最大章节数
  final int epubSize;

  /// 自定义导出章节范围
  final String? epubScope;

  const ExportConfig({
    required this.path,
    required this.type,
    this.epubSize = 1,
    this.epubScope,
  });
}

/// 书籍导出服务
class ExportBookService {
  static final ExportBookService _instance = ExportBookService._internal();
  factory ExportBookService() => _instance;
  ExportBookService._internal();

  ExportTask? _currentTask;

  /// 当前任务
  ExportTask? get currentTask => _currentTask;

  // ==================== 导出队列管理（对应原项目 waitExportBooks）====================

  /// 等待导出的书籍队列（对应原项目 waitExportBooks = linkedMapOf`<String, ExportConfig>`()）
  final Map<String, ExportConfig> _waitExportBooks = <String, ExportConfig>{};

  /// 导出进度映射（对应原项目 exportProgress）
  static final Map<String, int> exportProgress = {};

  /// 导出消息映射（对应原项目 exportMsg）
  static final Map<String, String> exportMsg = {};

  /// 是否正在处理队列（对应原项目 exportJob?.isActive）
  bool _isProcessing = false;

  /// 导出书籍
  ///
  /// [book] 待导出书籍
  /// [format] 导出格式
  /// [outputDir] 输出目录
  /// [epubSize] 分割导出时每个 EPUB 包含的最大章节数（对应原项目 ExportConfig.epubSize）
  /// [epubScope] 自定义导出章节范围，如 "1-5,8,10-18"（对应原项目 ExportConfig.epubScope）
  Future<String> exportBook(
    Book book,
    ExportFormat format,
    String outputDir, {
    int epubSize = 1,
    String? epubScope,
  }) async {
    try {
      // 对应原项目 L183: refreshChapterList(book) 导出前刷新本地书籍章节列表
      await _refreshChapterList(book);

      // 获取章节列表
      final chapters = await appDb.bookChapterDao.getChapterList(book.bookUrl);

      if (chapters.isEmpty) {
        throw Exception('没有可导出的章节');
      }

      // 自定义导出（按章节范围分割导出 EPUB）- 对应原项目 CustomExporter
      if (format == ExportFormat.epub &&
          epubScope != null &&
          epubScope.isNotEmpty) {
        return await _exportToEpubCustom(
          book,
          chapters,
          outputDir,
          epubScope,
          epubSize,
        );
      }

      // 生成输出文件名（对应原项目 book.getExportFileName）
      final fileName = book.getExportFileName(format.name);
      final outputPath = path.join(outputDir, fileName);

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
          content = await _exportToTxt(book, chapters, outputDir);
          break;
        case ExportFormat.epub:
          final epubBytes = await _exportToEpubBytes(book, chapters);
          // 写入 EPUB 文件（二进制）
          final file = File(outputPath);
          await file.writeAsBytes(epubBytes);

          // 导出到 WebDav（对应原项目 AppConfig.exportToWebDav）
          if (AppConfig.instance.exportToWebDav) {
            await AppWebDav().exportWebDavBytes(
              Uint8List.fromList(epubBytes),
              fileName,
            );
          }

          _currentTask = _currentTask!.copyWith(
            status: ExportStatus.completed,
            currentChapterIndex: chapters.length,
          );
          return outputPath;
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

      // 导出到 WebDav（对应原项目 AppConfig.exportToWebDav）
      if (AppConfig.instance.exportToWebDav) {
        final bytes = await file.readAsBytes();
        await AppWebDav().exportWebDavBytes(
          Uint8List.fromList(bytes),
          fileName,
        );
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

  // ==================== 导出队列管理（对应原项目 export() L166-213）===================

  /// 添加书籍到导出队列（对应原项目 onStartCommand IntentAction.start）
  ///
  /// 将书籍加入等待队列，如果当前没有导出任务在执行，则启动队列处理
  Future<void> addToQueue(
    Book book,
    ExportFormat format,
    String outputDir, {
    int epubSize = 1,
    String? epubScope,
  }) async {
    final bookUrl = book.bookUrl;
    if (exportProgress.containsKey(bookUrl)) {
      return; // 已在导出中
    }
    final config = ExportConfig(
      path: outputDir,
      type: format.name,
      epubSize: epubSize,
      epubScope: epubScope,
    );
    _waitExportBooks[bookUrl] = config;
    exportMsg[bookUrl] = AppI18n.t('export_wait');
    postEvent(EventBus.exportBook, bookUrl);
    await _processQueue();
  }

  /// 处理导出队列（对应原项目 export() L166-213）
  ///
  /// 循环处理队列中的书籍，直到队列为空
  Future<void> _processQueue() async {
    if (_isProcessing) {
      return; // 已有导出任务在执行
    }
    _isProcessing = true;
    try {
      while (_waitExportBooks.isNotEmpty) {
        final entry = _waitExportBooks.entries.first;
        final bookUrl = entry.key;
        final config = entry.value;

        exportProgress[bookUrl] = 0;
        _waitExportBooks.remove(bookUrl);

        final book = await appDb.bookDao.getBook(bookUrl);
        if (book == null) {
          exportMsg[bookUrl] = AppI18n.tFormat('export_get_book_error_arg', [
            bookUrl,
          ]);
          exportProgress.remove(bookUrl);
          postEvent(EventBus.exportBook, bookUrl);
          continue;
        }

        try {
          // 对应原项目 L183: refreshChapterList(book)
          await _refreshChapterList(book);

          final format = config.type.toLowerCase() == 'epub'
              ? ExportFormat.epub
              : ExportFormat.txt;

          await exportBook(
            book,
            format,
            config.path,
            epubSize: config.epubSize,
            epubScope: config.epubScope,
          );
          exportMsg[book.bookUrl] = AppI18n.t('export_success');
        } catch (e) {
          exportMsg[bookUrl] = e.toString();
          AppLog().put('导出书籍<${book.name}>出错', error: e);
        } finally {
          exportProgress.remove(bookUrl);
          postEvent(EventBus.exportBook, bookUrl);
        }
      }
    } finally {
      _isProcessing = false;
    }
  }

  /// 刷新本地书籍章节列表（对应原项目 refreshChapterList L215-227）
  ///
  /// 如果本地书籍文件已修改，重新解析章节列表并更新数据库
  Future<void> _refreshChapterList(Book book) async {
    // 对应原项目 L216-218: if (!book.isLocalModified()) return
    if (!await book.isLocalModified()) {
      return;
    }
    try {
      // 对应原项目 L220: LocalBook.getChapterList(book)
      final chapters = await LocalBookUtils.getChapterList(book);
      // 对应原项目 L222-225: 更新数据库
      await appDb.bookChapterDao.deleteByBook(book.bookUrl);
      await appDb.bookChapterDao.insertChaptersDirect(chapters);
      await appDb.bookDao.updateBook(book: book);
      // 对应原项目 L225: ReadBook.onChapterListUpdated(book)
      // 通知阅读器章节列表已更新，同步阅读状态（如调整章节索引、刷新 TextChapter 等）
      ReadBookNotifier.instance?.onChapterListUpdated(book);
    } catch (e) {
      AppLog().put('刷新章节列表失败: ${book.name}', error: e);
    }
  }

  /// 导出为TXT（对应原项目 exportTxt L235-270 + getAllContents L272-304）
  ///
  /// [outputDir] 输出目录，用于导出图片文件（对应原项目 exportPictureFile）
  Future<String> _exportToTxt(
    Book book,
    List<BookChapter> chapters, [
    String? outputDir,
  ]) async {
    final buffer = StringBuffer();

    // 添加书籍信息（对应原项目 L278-286）
    buffer.writeln(book.name);
    buffer.writeln(AppI18n.tFormat('author_show', [book.getRealAuthor()]));
    buffer.writeln(
      AppI18n.tFormat('intro_show', [
        '\n${HtmlFormatter.format(book.getDisplayIntro())}',
      ]),
    );
    buffer.writeln();

    // 获取内容处理器（对应原项目 L277）
    final contentProcessor = await ContentProcessor.getAsync(book);
    final useReplace =
        AppConfig.instance.exportUseReplace && book.getUseReplaceRule();
    final includeTitle = !AppConfig.instance.exportNoChapterName;
    final exportPictureFile = AppConfig.instance.exportPictureFile;

    // 对应原项目 L287-291: 并行导出线程数
    final threads = AppConfig.instance.parallelExportBook
        ? AppConst.maxThread
        : 1;

    // 对应原项目 L296: mapAsync(threads) { chapter -> getExportData(...) }
    // 使用 Future.wait 实现并行章节内容获取，但按顺序写入
    if (threads > 1) {
      // 并行导出：分批处理，每批 threads 个章节
      for (
        int batchStart = 0;
        batchStart < chapters.length;
        batchStart += threads
      ) {
        final batchEnd = (batchStart + threads > chapters.length)
            ? chapters.length
            : batchStart + threads;
        final batch = chapters.sublist(batchStart, batchEnd);

        // 并行获取章节内容
        final results = await Future.wait(
          batch.map(
            (chapter) => _getExportData(
              book,
              chapter,
              contentProcessor,
              useReplace,
              includeTitle,
            ),
          ),
        );

        // 按顺序写入（对应原项目 collectIndexed）
        for (int i = 0; i < results.length; i++) {
          final result = results[i];
          // 对应上游 ExportChapterContent：导出图片时剔除段评图标，
          // 不导出图片时连普通插图一起去掉，并清掉零宽字符
          buffer.writeln(
            exportPictureFile
                ? sanitizeExportContent(result)
                : removeExportImages(result),
          );

          // 导出图片文件
          if (exportPictureFile && outputDir != null) {
            final chapter = batch[i];
            try {
              String? content;
              if (BookType.hasType(book.type, BookType.local)) {
                content = await _getLocalBookContent(book, chapter);
              } else {
                content = await BookHelp.getContent(book, chapter);
              }
              if (content != null) {
                await _exportPictureFiles(book, chapter, content, outputDir);
              }
            } catch (e) {
              AppLog().put('导出图片文件失败', error: e);
            }
          }

          buffer.writeln();
        }

        // 更新进度（对应原项目 L299-300）
        _currentTask = _currentTask?.copyWith(currentChapterIndex: batchEnd);
        postEvent(EventBus.exportBook, book.bookUrl);
      }
    } else {
      // 串行导出（对应原项目 threads = 1 的情况）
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
              content = AppI18n.t('export_chapter_not_loaded');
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

            buffer.writeln(
              exportPictureFile
                  ? sanitizeExportContent(processedContent.toString())
                  : removeExportImages(processedContent.toString()),
            );

            // 导出图片文件（对应原项目 AppConfig.exportPictureFile）
            if (exportPictureFile && outputDir != null) {
              await _exportPictureFiles(book, chapter, content, outputDir);
            }
          } else {
            buffer.writeln(AppI18n.t('export_chapter_content_empty'));
          }
        } catch (e) {
          buffer.writeln(
            AppI18n.tFormat('export_get_chapter_content_failed_arg', [e]),
          );
        }

        buffer.writeln();
      }
    }

    return buffer.toString();
  }

  /// 获取导出数据（对应原项目 getExportData L306-340）
  ///
  /// 获取并处理单个章节的内容，用于并行导出
  Future<String> _getExportData(
    Book book,
    BookChapter chapter,
    ContentProcessor contentProcessor,
    bool useReplace,
    bool includeTitle,
  ) async {
    try {
      String? content;

      // 根据书籍类型选择获取方式
      if (BookType.hasType(book.type, BookType.local)) {
        content = await _getLocalBookContent(book, chapter);
      } else {
        content = await BookHelp.getContent(book, chapter);
        if (content == null || content.isEmpty) {
          content = AppI18n.t('export_chapter_not_loaded');
        }
      }

      if (content != null) {
        // 处理内容（对应原项目 L313-323）
        final processedContent = await contentProcessor.getContent(
          book,
          chapter..isVip = false, // 不导出vip标识
          content,
          includeTitle: includeTitle,
          useReplace: useReplace,
          chineseConvert: false,
          reSegment: false,
        );
        return processedContent.toString();
      } else {
        return AppI18n.t('export_chapter_content_empty');
      }
    } catch (e) {
      return AppI18n.tFormat('export_get_chapter_content_failed_arg', [e]);
    }
  }

  /// 导出章节中的图片文件（对应原项目 getExportData 中的图片导出逻辑）
  ///
  /// 将章节内容中的图片提取并保存到输出目录的子文件夹中
  Future<void> _exportPictureFiles(
    Book book,
    BookChapter chapter,
    String content,
    String outputDir,
  ) async {
    try {
      // 匹配图片标签（对应原项目 AppPattern.imgPattern）
      final matches = AppPattern.imgPattern.allMatches(content);

      for (final match in matches) {
        final src = match.group(1);
        if (src == null) continue;
        // 段评图标不导出成图片文件（对齐上游 ExportContentSanitizer）
        if (isExportReviewImage(src)) continue;

        // 获取图片绝对URL（对应原项目 NetworkUtils.getAbsoluteURL）
        final absoluteSrc = NetworkUtils.getAbsoluteURL(chapter.url, src);

        // 获取缓存中的图片文件（对应原项目 BookHelp.getImage）
        final imageFile = await BookHelp.getImage(book, absoluteSrc);
        if (await imageFile.exists()) {
          // 创建输出子目录: 书名_作者/images/章节标题
          final imageDir = path.join(
            outputDir,
            '${book.name}_${book.author}',
            'images',
            chapter.title,
          );
          await Directory(imageDir).create(recursive: true);

          // 复制图片文件（文件名: 章节索引-md5(src).jpg）
          final imageFileName = '${MD5Utils.md5Encode16(absoluteSrc)}.jpg';
          final destPath = path.join(imageDir, imageFileName);
          await imageFile.copy(destPath);
        }
      }
    } catch (e) {
      AppLog().put('导出图片文件失败: ${chapter.title}', error: e);
    }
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
          return AppI18n.tFormat('export_unsupported_format_arg', [extension]);
      }
    } catch (e) {
      return AppI18n.tFormat('export_get_chapter_content_failed_arg', [e]);
    }
  }

  /// 导出为EPUB（对应原项目 exportEpub L345-377）
  ///
  /// 返回 EPUB 文件的字节数组
  Future<List<int>> _exportToEpubBytes(
    Book book,
    List<BookChapter> chapters,
  ) async {
    try {
      // 创建 ZIP 归档（EPUB 本质上是 ZIP 文件）
      final archive = Archive();

      // 预计算章节显示标题（对应原项目 chapter.getDisplayTitle(contentProcessor.getTitleReplaceRules(), useReplace)）
      // 在生成 TOC/manifest/章节HTML前统一计算，确保标题一致
      final contentProcessor = await ContentProcessor.getAsync(book);
      final useReplace =
          AppConfig.instance.exportUseReplace && book.getUseReplaceRule();
      final displayTitles = <String>[];
      for (final chapter in chapters) {
        // 不导出vip标识（对应原项目 chapter.isVip = false）
        chapter.isVip = false;
        final title = chapter.getDisplayTitle(
          replaceRules: contentProcessor.getTitleReplaceRules(),
          useReplace: useReplace,
        );
        displayTitles.add(title);
      }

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
      const containerXml = '''<?xml version="1.0" encoding="UTF-8"?>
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
      final tocNcx = _generateTocNcx(book, chapters, displayTitles);
      final ncxData = utf8.encode(tocNcx);
      archive.addFile(ArchiveFile('OEBPS/toc.ncx', ncxData.length, ncxData));

      // 5. 创建 CSS 样式文件
      final cssContent = _generateCss();
      final cssData = utf8.encode(cssContent);
      archive.addFile(
        ArchiveFile('OEBPS/styles/main.css', cssData.length, cssData),
      );

      // 6. 设置封面图片（对应原项目 setCover L503-517）
      // 原项目使用 Glide 获取封面并嵌入 EPUB，Flutter 中使用 BookHelp 获取缓存封面
      await _setCover(book, archive);

      // 7. 创建封面 HTML
      final coverHtml = _generateCoverHtml(book);
      final coverData = utf8.encode(coverHtml);
      archive.addFile(
        ArchiveFile('OEBPS/Text/cover.html', coverData.length, coverData),
      );

      // 8. 创建简介 HTML
      final introHtml = _generateIntroHtml(book);
      final introData = utf8.encode(introHtml);
      archive.addFile(
        ArchiveFile('OEBPS/Text/intro.html', introData.length, introData),
      );

      // 9. 创建章节 HTML 文件（包含图片嵌入 fixPic）
      await _generateChapters(book, chapters, archive, displayTitles);

      // 10. 编码为 ZIP 字节（对应原项目 EpubWriter().write）
      final bytes = await _encodeZip(archive);

      if (bytes.isEmpty) {
        throw Exception('EPUB编码失败');
      }

      return bytes;
    } catch (e) {
      throw Exception('EPUB导出失败: $e');
    }
  }

  /// 将归档编码为 ZIP 字节
  ///
  /// ZIP 压缩是纯 CPU 密集的**同步**操作，一本上千章的 EPUB 会连续占用主线程
  /// 数秒，期间 UI 完全冻结：导出进度停止刷新、取消按钮点不动。
  /// 放到独立 isolate 中执行可让主线程保持响应。
  ///
  /// 若跨 isolate 传递归档对象失败（例如包含不可发送的内部状态），
  /// 退回主线程同步编码，保证功能不受影响。
  static Future<List<int>> _encodeZip(Archive archive) async {
    try {
      return await Isolate.run(() => ZipEncoder().encode(archive));
    } catch (_) {
      return ZipEncoder().encode(archive);
    }
  }

  /// 设置 EPUB 封面图片（对应原项目 setCover L503-517）
  ///
  /// 原项目使用 Glide 获取封面文件并设置为 epubBook.coverImage
  /// Flutter 中获取缓存封面并添加到 EPUB 归档的 OEBPS/Images/cover.jpg
  Future<void> _setCover(Book book, Archive archive) async {
    try {
      final coverUrl = book.getDisplayCover();
      if (coverUrl == null || coverUrl.isEmpty) {
        return;
      }
      // 对应原项目 Glide.with(this).asFile().load(book.getDisplayCover()).submit().get()
      // Flutter 中使用 BookHelp.getImage 获取缓存封面文件
      final coverFile = await BookHelp.getImage(book, coverUrl);
      if (await coverFile.exists()) {
        final coverBytes = await coverFile.readAsBytes();
        // 对应原项目 epubBook.coverImage = LazyResource(provider, "Images/cover.jpg")
        archive.addFile(
          ArchiveFile('OEBPS/Images/cover.jpg', coverBytes.length, coverBytes),
        );
      }
    } catch (e) {
      // 对应原项目 L514-516: AppLog.put("获取书籍封面出错\n${it.localizedMessage}", it)
      AppLog().put('获取书籍封面出错\n$e');
    }
  }

  /// 自定义导出 EPUB（按章节范围分割导出）- 对应原项目 CustomExporter
  ///
  /// [scopeStr] 章节范围字符串，如 "1-5,8,10-18"
  /// [size] 每个 EPUB 文件包含的最大章节数
  Future<String> _exportToEpubCustom(
    Book book,
    List<BookChapter> chapters,
    String outputDir,
    String scopeStr,
    int size,
  ) async {
    // 解析章节范围（对应原项目 parseScope）
    final scope = _parseScope(scopeStr);
    // 过滤超出章节总数的索引（对应原项目 scope.filter { it < count }）
    final validScope = scope.where((idx) => idx < chapters.length).toSet();

    if (validScope.isEmpty) {
      throw Exception('章节范围内无有效章节');
    }

    // 获取范围内章节列表
    final scopedChapters = <BookChapter>[];
    for (int i = 0; i < chapters.length; i++) {
      if (validScope.contains(i)) {
        scopedChapters.add(chapters[i]);
      }
      if (scopedChapters.length == validScope.length) break;
    }

    if (scopedChapters.isEmpty) {
      throw Exception('书籍<${book.name}>未找到章节信息');
    }

    // 计算分割后的 EPUB 数量
    final epubCount = (scopedChapters.length / size).ceil();
    String? lastOutputPath;

    _currentTask = ExportTask(
      book: book,
      format: ExportFormat.epub,
      outputPath: outputDir,
      totalChapters: scopedChapters.length,
      status: ExportStatus.exporting,
    );

    for (int epubIndex = 0; epubIndex < epubCount; epubIndex++) {
      // 计算当前 EPUB 包含的章节范围
      final start = epubIndex * size;
      final end = (epubIndex + 1) * size;
      final epubChapters = scopedChapters.sublist(
        start,
        end > scopedChapters.length ? scopedChapters.length : end,
      );

      // 生成分割 EPUB 文件名（对应原项目 getExportFileName("epub", epubIndex + 1)）
      final fileName = book.getExportFileName('epub', epubIndex + 1);
      final outputPath = path.join(outputDir, fileName);

      // 生成 EPUB 字节
      final epubBytes = await _exportToEpubBytes(book, epubChapters);

      // 写入文件
      final file = File(outputPath);
      await file.writeAsBytes(epubBytes);

      // 导出到 WebDav（对应原项目 AppConfig.exportToWebDav）
      if (AppConfig.instance.exportToWebDav) {
        await AppWebDav().exportWebDavBytes(
          Uint8List.fromList(epubBytes),
          fileName,
        );
      }

      _currentTask = _currentTask?.copyWith(
        currentChapterIndex: end > scopedChapters.length
            ? scopedChapters.length
            : end,
      );

      lastOutputPath = outputPath;
    }

    _currentTask = _currentTask?.copyWith(
      status: ExportStatus.completed,
      currentChapterIndex: scopedChapters.length,
    );

    return lastOutputPath ?? outputDir;
  }

  /// 解析章节范围字符串（对应原项目 CustomExporter.parseScope）
  ///
  /// 格式: "1-5,8,10-18" → {1,2,3,4,5,8,10,11,12,13,14,15,16,17,18}
  Set<int> _parseScope(String scopeStr) {
    final result = <int>{};
    final parts = scopeStr.split(',');
    for (final part in parts) {
      final trimmed = part.trim();
      if (trimmed.isEmpty) continue;
      if (trimmed.contains('-')) {
        final range = trimmed.split('-');
        if (range.length == 2) {
          final start = int.tryParse(range[0].trim());
          final end = int.tryParse(range[1].trim());
          if (start != null && end != null && start <= end) {
            for (int i = start; i <= end; i++) {
              result.add(i);
            }
          }
        }
      } else {
        final num = int.tryParse(trimmed);
        if (num != null) {
          result.add(num);
        }
      }
    }
    return result;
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
  ///
  /// [displayTitles] 预计算的章节显示标题（对应原项目 chapter.getDisplayTitle 结果）
  /// 支持父子章节结构：isVolume 为 true 的章节作为父节点，后续非卷章节作为子节点
  String _generateTocNcx(
    Book book,
    List<BookChapter> chapters,
    List<String> displayTitles,
  ) {
    final buffer = StringBuffer();
    buffer.writeln('<?xml version="1.0" encoding="UTF-8"?>');
    buffer.writeln(
      '<ncx xmlns="http://www.daisy.org/z3986/2005/ncx/" version="2005-1">',
    );
    buffer.writeln('  <head>');
    buffer.writeln('    <meta name="dtb:uid" content="${book.bookUrl}"/>');
    buffer.writeln('    <meta name="dtb:depth" content="2"/>');
    buffer.writeln('    <meta name="dtb:totalPageCount" content="0"/>');
    buffer.writeln('    <meta name="dtb:maxPageNumber" content="0"/>');
    buffer.writeln('  </head>');

    buffer.writeln(
      '  <docTitle><text>${_escapeXml(book.name)}</text></docTitle>',
    );
    buffer.writeln('  <navMap>');

    // 父子章节结构（对应原项目 setEpubContent 中的 parentSection 逻辑）
    // isVolume 为 true 的章节作为父节点，后续非卷章节作为子节点
    bool inParent = false;
    int navPointId = 1;

    for (int i = 0; i < chapters.length; i++) {
      final chapter = chapters[i];
      final title = displayTitles[i];

      if (chapter.isVolume) {
        // 卷章节：关闭上一个父节点，开启新的父节点
        // 对应原项目: parentSection = epubBook.addSection(title, chapterResource)
        if (inParent) {
          buffer.writeln('    </navPoint>');
        }
        buffer.writeln(
          '    <navPoint id="navPoint-$navPointId" playOrder="$navPointId">',
        );
        buffer.writeln(
          '      <navLabel><text>${_escapeXml(title)}</text></navLabel>',
        );
        buffer.writeln('      <content src="Text/chapter_$i.html"/>');
        inParent = true;
        navPointId++;
      } else if (inParent) {
        // 非卷章节且有父节点：作为子节点
        // 对应原项目: epubBook.addSection(parentSection, title, chapterResource)
        buffer.writeln(
          '      <navPoint id="navPoint-$navPointId" playOrder="$navPointId">',
        );
        buffer.writeln(
          '        <navLabel><text>${_escapeXml(title)}</text></navLabel>',
        );
        buffer.writeln('        <content src="Text/chapter_$i.html"/>');
        buffer.writeln('      </navPoint>');
        navPointId++;
      } else {
        // 非卷章节且无父节点：作为顶层节点
        // 对应原项目: epubBook.addSection(title, chapterResource)
        buffer.writeln(
          '    <navPoint id="navPoint-$navPointId" playOrder="$navPointId">',
        );
        buffer.writeln(
          '      <navLabel><text>${_escapeXml(title)}</text></navLabel>',
        );
        buffer.writeln('      <content src="Text/chapter_$i.html"/>');
        buffer.writeln('    </navPoint>');
        navPointId++;
      }
    }

    // 关闭最后一个未关闭的父节点
    if (inParent) {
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
  <title>${AppI18n.t('img_cover')}</title>
  <link rel="stylesheet" type="text/css" href="../styles/main.css"/>
</head>
<body>
  <h1>${_escapeXml(book.name)}</h1>
  <p>${AppI18n.tFormat('author_show', [_escapeXml(book.getRealAuthor())])}</p>
</body>
</html>''';
  }

  /// 生成简介 HTML
  String _generateIntroHtml(Book book) {
    return '''<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE html>
<html xmlns="http://www.w3.org/1999/xhtml">
<head>
  <title>${AppI18n.t('export_intro_label')}</title>
  <link rel="stylesheet" type="text/css" href="../styles/main.css"/>
</head>
<body>
  <h1>${AppI18n.t('export_intro_label')}</h1>
  <p>${_escapeXml(HtmlFormatter.format(book.getDisplayIntro()))}</p>
</body>
</html>''';
  }

  /// 生成章节 HTML 文件（对应原项目 setEpubContent L519-584）
  ///
  /// 包含图片嵌入（fixPic）和并行导出支持
  Future<void> _generateChapters(
    Book book,
    List<BookChapter> chapters,
    Archive archive,
    List<String> displayTitles,
  ) async {
    final contentProcessor = await ContentProcessor.getAsync(book);
    final useReplace =
        AppConfig.instance.exportUseReplace && book.getUseReplaceRule();

    // 对应原项目 L527-531: 并行导出线程数
    final threads = AppConfig.instance.parallelExportBook
        ? AppConst.maxThread
        : 1;

    // 对应原项目 L537: mapAsyncIndexed(threads) { index, chapter -> ... }
    // 使用 Future.wait 实现并行章节内容获取
    if (threads > 1) {
      // 并行导出：分批处理，每批 threads 个章节
      for (
        int batchStart = 0;
        batchStart < chapters.length;
        batchStart += threads
      ) {
        final batchEnd = (batchStart + threads > chapters.length)
            ? chapters.length
            : batchStart + threads;
        final batch = chapters.sublist(batchStart, batchEnd);

        final results = await Future.wait(
          batch.asMap().entries.map((entry) async {
            final batchIndex = entry.key;
            final globalIndex = batchStart + batchIndex;
            final chapter = entry.value;
            return await _processChapter(
              book,
              chapter,
              globalIndex,
              contentProcessor,
              useReplace,
              displayTitles[globalIndex],
            );
          }),
        );

        // 按顺序写入归档
        for (final result in results) {
          if (result != null) {
            // 添加图片资源到归档（对应原项目 L575: epubBook.resources.addAll(resources)）
            for (final resourceFile in result.imageResources) {
              archive.addFile(resourceFile);
            }
            archive.addFile(result.chapterFile);
          }
        }

        // 更新进度（对应原项目 L572-573）
        _currentTask = _currentTask?.copyWith(currentChapterIndex: batchEnd);
        postEvent(EventBus.exportBook, book.bookUrl);
      }
    } else {
      // 串行导出（对应原项目 threads = 1 的情况）
      for (int i = 0; i < chapters.length; i++) {
        final chapter = chapters[i];

        _currentTask = _currentTask?.copyWith(currentChapterIndex: i + 1);

        final result = await _processChapter(
          book,
          chapter,
          i,
          contentProcessor,
          useReplace,
          displayTitles[i],
        );

        if (result != null) {
          // 添加图片资源到归档
          for (final resourceFile in result.imageResources) {
            archive.addFile(resourceFile);
          }
          archive.addFile(result.chapterFile);
        }

        postEvent(EventBus.exportBook, book.bookUrl);
      }
    }
  }

  /// 处理单个章节（对应原项目 setEpubContent 中的 mapAsyncIndexed 块）
  ///
  /// 获取章节内容、修复图片、生成 HTML
  Future<_ChapterResult?> _processChapter(
    Book book,
    BookChapter chapter,
    int index,
    ContentProcessor contentProcessor,
    bool useReplace,
    String displayTitle,
  ) async {
    try {
      // 获取章节内容
      String? content;
      if (BookType.hasType(book.type, BookType.local)) {
        content = await _getLocalBookContent(book, chapter);
      } else {
        content = await BookHelp.getContent(book, chapter);
        if (content == null || content.isEmpty) {
          content = chapter.isVolume ? '' : 'null';
        }
      }

      // 对应原项目 L538-543: fixPic 修复图片并嵌入资源
      final (contentFix, imageResources) = await _fixPic(
        book,
        content ?? '',
        chapter,
      );

      // 不导出vip标识
      chapter.isVip = false;

      // 处理内容（对应原项目 L545-555）
      final processedContent = await contentProcessor.getContent(
        book,
        chapter,
        contentFix,
        includeTitle: false,
        useReplace: useReplace,
        chineseConvert: false,
        reSegment: false,
      );

      // 章节标题：移除VIP锁图标（对应原项目 title.replace("\uD83D\uDD12", "")）
      final chapterTitle = displayTitle.replaceAll('\uD83D\uDD12', '');

      // 生成 HTML
      final html =
          '''<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE html>
<html xmlns="http://www.w3.org/1999/xhtml">
<head>
  <title>${_escapeXml(chapterTitle)}</title>
  <link rel="stylesheet" type="text/css" href="../styles/main.css"/>
</head>
<body>
  <h2>${_escapeXml(chapterTitle)}</h2>
  ${processedContent.toString().replaceAll('\n', '<br/>\n  ')}
</body>
</html>''';

      final htmlData = utf8.encode(html);
      final chapterFile = ArchiveFile(
        'OEBPS/Text/chapter_$index.html',
        htmlData.length,
        htmlData,
      );

      return _ChapterResult(chapterFile, imageResources);
    } catch (e) {
      AppLog().put('导出书籍出错', error: e);
      return null;
    }
  }

  /// 修复图片并嵌入 EPUB 资源（对应原项目 fixPic L593-622）
  ///
  /// 解析内容中的 img 标签，获取缓存图片并添加到 EPUB 归档
  /// 同时将图片 src 替换为 EPUB 内部路径
  ///
  /// 返回: (修复后的内容, 图片资源文件列表)
  Future<(String, List<ArchiveFile>)> _fixPic(
    Book book,
    String content,
    BookChapter chapter,
  ) async {
    final data = StringBuffer();
    final resources = <ArchiveFile>[];

    // 对应原项目 L600: content.split("\n").forEach { text -> ... }
    for (final text in content.split('\n')) {
      var text1 = text;
      // 对应原项目 L602: AppPattern.imgPattern.matcher(text)
      for (final match in AppPattern.imgPattern.allMatches(text)) {
        final src = match.group(1);
        if (src == null) continue;
        // 对应原项目 L605: NetworkUtils.getAbsoluteURL(chapter.url, it)
        final absoluteSrc = NetworkUtils.getAbsoluteURL(chapter.url, src);
        // 对应原项目 L607-609: 生成 href
        final md5 = MD5Utils.md5Encode16(absoluteSrc);
        final suffix = _getImageSuffix(absoluteSrc);
        final href = 'Images/$md5.$suffix';
        // 对应原项目 L610-615: BookHelp.getImage(book, src) + vFile.exists()
        final imageFile = await BookHelp.getImage(book, absoluteSrc);
        if (await imageFile.exists()) {
          final imageBytes = await imageFile.readAsBytes();
          // 对应原项目 L613-614: resources.add(img)
          resources.add(
            ArchiveFile('OEBPS/$href', imageBytes.length, imageBytes),
          );
        }
        // 替换 src 为 EPUB 内部路径（对应原项目 L616: text1 = text1.replace(src, "../${href}")）
        text1 = text1.replaceAll(src, '../$href');
      }
      data.writeln(text1);
    }

    return (data.toString(), resources);
  }

  /// 获取图片后缀名（对应原项目 BookHelp.getImageSuffix → UrlUtil.getSuffix）
  String _getImageSuffix(String src) {
    return UrlUtils.getSuffix(src, 'jpg');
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
    buffer.writeln(
      '  <p><strong>${AppI18n.t('export_label_author_colon')}</strong>${book.getRealAuthor()}</p>',
    );
    buffer.writeln(
      '  <p><strong>${AppI18n.t('export_label_intro_colon')}</strong>${HtmlFormatter.format(book.getDisplayIntro())}</p>',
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
            content = AppI18n.t('export_chapter_not_loaded');
          }
        }

        if (content != null && content.isNotEmpty) {
          // 将换行符转换为 <br> 标签
          final htmlContent = content.replaceAll('\n', '<br>\n    ');
          buffer.writeln('    $htmlContent');
        } else {
          buffer.writeln(
            '    <p>${AppI18n.t('export_chapter_content_empty')}</p>',
          );
        }
      } catch (e) {
        buffer.writeln(
          '    <p>${AppI18n.tFormat('export_get_chapter_content_failed_arg', [e])}</p>',
        );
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
  /// 统一委托给 [AppCharset]：Big5 / EUC-KR 走项目自带码表，其余走
  /// `charset` 包与 Rust encoding_rs，认不出的名字才回退 UTF-8。
  /// 此前这里手写 switch 且 Big5 分支直接 `return utf8`（尽管项目已有
  /// `big5_codec.dart`），繁体书源导出会整篇乱码。
  /// 注意不能把 Big5-HKSCS 也指向 Big5 —— JDK 里它是另一张表。
  Encoding _getEncoding(String charset) =>
      AppCharset.getByName(charset, utf8) ?? utf8;
}

/// 章节处理结果（对应原项目 ExportChapter 数据类）
class _ChapterResult {
  /// 章节HTML文件
  final ArchiveFile chapterFile;

  /// 图片资源文件列表
  final List<ArchiveFile> imageResources;

  _ChapterResult(this.chapterFile, this.imageResources);
}

/// 全局导出服务实例
final exportService = ExportBookService();
