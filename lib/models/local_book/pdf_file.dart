/// PDF文件解析器 - 对应原 Android 项目的 model/localBook/PdfFile.kt
///
/// 使用 pdfrx 渲染PDF页面为图片（跨平台）
///
/// 注意：原项目不提取PDF元数据，仅从文件名推断书名
library;

import '../../utils/app_paths.dart';

import 'package:legava/generated/i18n_keys.dart';

import 'dart:async';
import 'dart:isolate';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/widgets.dart' show WidgetsBinding;
import 'package:path/path.dart' as path;
import 'package:pdfrx/pdfrx.dart'; // PDF渲染库（基于PDFium，跨平台）
import 'package:image/image.dart' as img;

import '../../constants/app_log.dart';
import '../../data/entities/book.dart';
import '../../data/entities/book_chapter.dart';
import '../local_book/base_local_book_parse.dart';
import '../../utils/md5_utils.dart';
import '../../utils/app_i18n.dart'; // AppI18n

/// 在 isolate 内把 RGBA 像素编码为 JPEG（质量 90，与原项目一致）。
Future<Uint8List> _encodeJpeg(Uint8List pixels, int width, int height) =>
    Isolate.run(() {
      // 复制成独立 buffer，避免原像素是带 offset 的子视图时被误读。
      final safePixels = Uint8List.fromList(pixels);
      final image = img.Image.fromBytes(
        width: width,
        height: height,
        bytes: safePixels.buffer,
        order: img.ChannelOrder.rgba,
      );
      return Uint8List.fromList(img.encodeJpg(image, quality: 90));
    });

/// PDF文件解析器
class PdfFile implements BaseLocalBookParse {
  Book _book;

  /// PDF分页尺寸（与原项目PAGE_SIZE=10一致）
  static const int pageSize = 10;

  // ==================== 单例缓存（对应原项目 companion object 中的 pFile）====================

  /// 单例缓存实例（对应原项目 companion object 中的 pFile）
  static PdfFile? _pFile;

  /// 获取缓存的 PdfFile 实例（对应原项目 getPFile）
  ///
  /// 如果缓存实例的 bookUrl 与当前 book 不一致，则重新创建
  static PdfFile _getPFile(Book book) {
    if (_pFile == null || _pFile!._book.bookUrl != book.bookUrl) {
      // 切书时必须关闭旧 PdfDocument，否则 PDFium 原生资源会一直占用。
      _pFile?._closePdf();
      _pFile = PdfFile._internal(book);
      return _pFile!;
    }
    _pFile!._book = book;
    return _pFile!;
  }

  PdfFile._internal(this._book);

  // ==================== PDF 文档管理 ====================

  /// 缓存的 PDF 文档（对应原项目 pdfRenderer 字段）
  PdfDocument? _pdfDocument;

  /// 获取PDF文档（用于页面渲染），使用缓存避免重复读取
  Future<PdfDocument> _getPdfDocument() async {
    if (_pdfDocument != null) {
      return _pdfDocument!;
    }
    final file = File(_book.bookUrl);
    _pdfDocument = await PdfDocument.openFile(file.path);
    return _pdfDocument!;
  }

  /// 关闭PDF文档（对应原项目 closePdf）
  void _closePdf() {
    unawaited(_pdfDocument?.dispose());
    _pdfDocument = null;
  }

  // ==================== 渲染尺寸策略（对应原项目 SystemUtils.screenWidthPx）====================

  /// 获取屏幕宽度（逻辑像素）
  ///
  /// 对应原项目使用 SystemUtils.screenWidthPx 作为渲染宽度
  /// Flutter 中使用屏幕逻辑宽度
  static double get _screenWidth {
    try {
      final binding = WidgetsBinding.instance;
      final view = binding.platformDispatcher.views.first;
      final physicalSize = view.physicalSize;
      final devicePixelRatio = view.devicePixelRatio;
      return physicalSize.width / devicePixelRatio;
    } catch (e) {
      // 降级方案：默认 360 逻辑像素
      return 360.0;
    }
  }

  // ==================== BaseLocalBookParse 接口实现 ====================

  @override
  Future<void> upBookInfo(Book book) async {
    try {
      // 更新封面（渲染第一页）
      await _upBookCover(true);

      // 如果书名为空，从文件名推断（与原项目完全一致）
      // 原项目：book.name = book.originName.replace(".pdf", "")
      if (book.name.isEmpty) {
        book.name = path.basenameWithoutExtension(book.bookUrl);
      }
    } catch (e) {
      // 对应原项目 AppLog.put("加载书籍封面失败\n${e.localizedMessage}", e)
      AppLog().put('更新PDF书籍信息失败', error: e);
      book.intro = AppI18n.t('book_import_error'); // 与原项目一致
      // 对应原项目 pFile = null（清除缓存实例）
      _pFile = null;
    }
  }

  @override
  Future<List<BookChapter>> getChapterList(Book book) async {
    try {
      final pdfDoc = await _getPdfDocument();
      final chapters = <BookChapter>[];

      final pageCount = pdfDoc.pages.length;
      if (pageCount <= 0) {
        return chapters;
      }

      // PDF按每10页分章（与原项目PAGE_SIZE=10一致）
      final chapterCount = (pageCount / pageSize).ceil();

      for (int i = 0; i < chapterCount; i++) {
        final chapter = BookChapter(
          title: I18nFmt.segmentN(i), // 与原项目一致
          url: '$i', // 使用章节索引作为URL
        );
        chapters.add(chapter);
      }

      return chapters;
    } catch (e) {
      AppLog().put('解析PDF章节列表失败', error: e);
      return [];
    }
  }

  @override
  Future<String?> getContent(Book book, BookChapter chapter) async {
    try {
      // 从章节URL中获取章节索引
      final chapterIndex = int.tryParse(chapter.url);
      if (chapterIndex == null) {
        return null;
      }

      final pdfDoc = await _getPdfDocument();
      final pageCount = pdfDoc.pages.length;

      // 计算该章节包含的页面范围
      final startPage = chapterIndex * pageSize;
      final endPage = ((chapterIndex + 1) * pageSize).clamp(0, pageCount);

      if (startPage >= pageCount) {
        return null;
      }

      // 生成HTML内容，包含所有页面的图片引用（与原项目一致）
      final buffer = StringBuffer();
      for (int pageIndex = startPage; pageIndex < endPage; pageIndex++) {
        buffer.writeln('<img src="$pageIndex">');
      }

      return buffer.toString();
    } catch (e) {
      AppLog().put('获取PDF章节内容失败', error: e);
      return null;
    }
  }

  @override
  Future<List<int>?> getImage(Book book, String href) async {
    try {
      // 从href中获取页面索引
      final pageIndex = int.tryParse(href);
      if (pageIndex == null) {
        return null;
      }

      final pdfDoc = await _getPdfDocument();

      if (pageIndex < 0 || pageIndex >= pdfDoc.pages.length) {
        return null;
      }

      // 渲染页面为图片（对应原项目 openPdfPage）
      final page = pdfDoc.pages[pageIndex];

      // 使用屏幕宽度作为渲染宽度，高度按页面比例计算（对应原项目）
      // 原项目：createBitmap(screenWidthPx, (screenWidthPx * page.height / page.width).toInt())
      final renderWidth = _screenWidth;
      final renderHeight = renderWidth * page.height / page.width;

      final pageImage = await page.render(
        width: renderWidth.toInt(),
        height: renderHeight.toInt(),
      );

      if (pageImage == null) {
        return null;
      }

      // JPEG 编码是纯 CPU 工作，放到 isolate 避免阻塞主 isolate。
      return await _encodeJpeg(
        pageImage.pixels,
        pageImage.width,
        pageImage.height,
      );
    } catch (e) {
      AppLog().put('获取PDF图片失败', error: e);
      return null;
    }
  }

  // ==================== 封面相关 ====================

  /// 更新书籍封面（完全对齐原项目）
  Future<void> _upBookCover(bool isFirst) async {
    try {
      final pdfDoc = await _getPdfDocument();

      // 获取封面路径
      if (_book.coverUrl == null || _book.coverUrl!.isEmpty) {
        _book.coverUrl = await _getCoverPath();
      }

      // 快速检查：如果封面已存在，直接返回
      if (isFirst && File(_book.coverUrl!).existsSync()) {
        return;
      }

      // 使用pdfrx渲染第一页为图片（与原项目一致）
      if (pdfDoc.pages.isNotEmpty) {
        final page = pdfDoc.pages[0]; // 第一页（索引从0开始）

        // 使用屏幕宽度作为渲染宽度，高度按页面比例计算（对应原项目）
        final renderWidth = _screenWidth;
        final renderHeight = renderWidth * page.height / page.width;

        final pageImage = await page.render(
          width: renderWidth.toInt(),
          height: renderHeight.toInt(),
        );

        if (pageImage != null) {
          final jpeg = await _encodeJpeg(
            pageImage.pixels,
            pageImage.width,
            pageImage.height,
          );
          final coverFile = File(_book.coverUrl!);
          await coverFile.writeAsBytes(jpeg);
        }
      }
    } catch (e) {
      // 对应原项目 AppLog.put("加载书籍封面失败\n${e.localizedMessage}", e)
      AppLog().put('更新PDF封面失败', error: e);
    }
  }

  /// 获取封面文件路径（与原项目的 LocalBook.getCoverPath 一致）
  Future<String> _getCoverPath() async {
    final coversDir = Directory(await AppPaths.coversDir);

    // 使用 bookUrl 的 MD5 作为文件名
    final fileName = '${MD5Utils.md5Encode(_book.bookUrl)}.jpg';
    return '${coversDir.path}/$fileName';
  }

  // ==================== 静态方法（通过单例缓存调用，对应原项目 companion object）====================

  /// 静态方法：解析章节列表（通过单例缓存）
  static Future<List<BookChapter>> parseChapterList(Book book) async {
    final pFile = _getPFile(book);
    return await pFile.getChapterList(book);
  }

  /// 静态方法：解析内容（通过单例缓存）
  static Future<String?> parseContent(Book book, BookChapter chapter) async {
    final pFile = _getPFile(book);
    return await pFile.getContent(book, chapter);
  }

  /// 静态方法：更新书籍信息（通过单例缓存）
  static Future<void> parseUpBookInfo(Book book) async {
    final pFile = _getPFile(book);
    await pFile.upBookInfo(book);
  }

  /// 静态方法：解析图片（通过单例缓存）
  static Future<List<int>?> parseImage(Book book, String href) async {
    final pFile = _getPFile(book);
    return await pFile.getImage(book, href);
  }

  /// 清除单例缓存（对应原项目 pFile = null）
  static void clearCache() {
    _pFile?._closePdf();
    _pFile = null;
  }

  /// 析构时关闭PDF文档（对应原项目 finalize）
  void dispose() {
    _closePdf();
  }
}
