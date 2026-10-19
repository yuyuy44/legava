import 'dart:async';
import 'dart:io';

import '../../bootstrap/app_container.dart'; // appContainer（全局唯一容器）
import '../../data/app_database.dart';
import '../../data/entities/book.dart';
import '../../data/entities/book_chapter.dart';
import '../../data/entities/book_progress.dart';
import '../../helpers/book/book_help.dart'; // BookHelp
import '../../helpers/book/content_processor.dart'; // ContentProcessor
import '../../helpers/cache_manager.dart';
import '../../helpers/config/app_config.dart';
import '../../helpers/app_webdav.dart'; // AppWebDav
import '../../view_models/local_book.dart'; // LocalBook
import '../../view_models/read_book.dart'; // ReadBook - Riverpod Provider
import '../../view_models/web_book.dart'; // WebBook
import '../../utils/app_i18n.dart';
import '../../utils/json_utils.dart';
import '../../utils/string_extensions.dart'; // cnCompare（中文拼音排序）
import '../return_data.dart';

/// 书籍控制器（对应原项目 api/controller/BookController.kt）
///
/// 提供书籍相关的 API 接口，包括：
/// - 获取书架列表
/// - 获取封面/图片
/// - 更新目录
/// - 获取章节列表和正文
/// - 保存/删除书籍
/// - 保存进度
/// - 添加本地书籍
/// - Web 阅读配置管理
///
/// 原项目位置：io.legado.app.api.controller.BookController (Line 1-326)
class BookController {
  /// 书架所有书籍
  ///
  /// 对应原项目 Line 46-64:
  static Future<ReturnData> get bookshelf async {
    final books = await appDb.bookDao.all;
    final returnData = ReturnData();

    if (books.isEmpty) {
      return returnData.setErrorMsg(AppI18n.t('no_book_added'));
    }

    List<Book> sortedBooks;
    final config = AppConfig();
    switch (config.bookshelfSort) {
      case 1:
        // 按最新章节时间降序
        sortedBooks = books.toList()
          ..sort((a, b) => b.latestChapterTime.compareTo(a.latestChapterTime));
        break;
      case 2:
        // 按书名中文排序（对应原项目 o1.name.cnCompare(o2.name)）
        sortedBooks = books.toList()..sort((a, b) => a.name.cnCompare(b.name));
        break;
      case 3:
        // 按自定义顺序
        sortedBooks = books.toList()
          ..sort((a, b) => a.order.compareTo(b.order));
        break;
      default:
        // 按最近阅读时间降序
        sortedBooks = books.toList()
          ..sort((a, b) => b.durChapterTime.compareTo(a.durChapterTime));
    }

    return returnData.setData(sortedBooks);
  }

  /// 获取封面
  ///
  /// 对应原项目 Line 69-94:
  ///
  /// **注意**：Flutter 中图片处理与 Android 不同，此方法简化为返回封面路径
  static ReturnData getCover(Map<String, List<String>> parameters) {
    final returnData = ReturnData();
    final coverPath = parameters['path']?.firstOrNull;

    if (coverPath == null || coverPath.isEmpty) {
      return returnData.setErrorMsg(AppI18n.t('cover_path_empty'));
    }

    // Flutter 优化实现：返回封面文件路径
    // 原项目使用 Glide 加载并缓存 Bitmap
    // Flutter 需要使用 Image.file 或 Image.network
    final file = File(coverPath);
    if (file.existsSync()) {
      return returnData.setData(coverPath);
    } else {
      return returnData.setErrorMsg(
        AppI18n.tFormat('cover_file_not_exist', [coverPath]),
      );
    }
  }

  /// 获取正文图片
  ///
  /// 对应原项目 Line 99-117:
  ///
  /// **注意**：Flutter 中图片处理不同，简化为返回图片路径
  static ReturnData getImg(Map<String, List<String>> parameters) {
    final returnData = ReturnData();
    final bookUrl = parameters['url']?.firstOrNull;
    if (bookUrl == null || bookUrl.isEmpty) {
      return returnData.setErrorMsg(AppI18n.t('book_url_empty'));
    }

    final src = parameters['path']?.firstOrNull;
    if (src == null || src.isEmpty) {
      return returnData.setErrorMsg(AppI18n.t('image_link_empty'));
    }

    // Flutter 优化实现：返回图片 URL
    // 原项目使用 ImageProvider 缓存和加载图片
    // Flutter 需要使用 cached_network_image 或类似库
    return returnData.setData(src);
  }

  /// 更新目录
  ///
  /// 对应原项目 Line 122-153:
  static Future<ReturnData> refreshToc(
    Map<String, List<String>> parameters,
  ) async {
    final returnData = ReturnData();
    final bookUrl = parameters['url']?.firstOrNull;

    if (bookUrl == null || bookUrl.isEmpty) {
      return returnData.setErrorMsg(AppI18n.t('param_url_empty_book'));
    }

    final book = await appDb.bookDao.getBook(bookUrl);
    if (book == null) {
      return returnData.setErrorMsg(AppI18n.t('book_not_in_db'));
    }

    try {
      List<BookChapter> toc;

      if (book.isLocal) {
        // 本地书籍：调用 LocalBookUtils.getChapterList（对应原项目 Line 165-167）
        toc = await LocalBookUtils.getChapterList(book);
      } else {
        // 在线书籍：调用 WebBook.getChapterListAwait（对应原项目 Line 169-175）
        final bookSource = await appDb.bookSourceDao.getBookSource(book.origin);
        if (bookSource == null) {
          return returnData.setErrorMsg(
            AppI18n.tFormat('book_source_not_found_arg', [book.origin]),
          );
        }

        // 如果 tocUrl 为空，先获取书籍信息
        if (book.tocUrl.isEmpty) {
          await WebBook.getBookInfoAwait(bookSource, book);
        }

        // 获取章节列表
        toc = await WebBook.getChapterListAwait(bookSource, book);
      }

      if (toc.isEmpty) {
        return returnData.setErrorMsg(AppI18n.t('toc_empty'));
      }

      // 删除旧目录并插入新目录（对应原项目 Line 178-180）
      await appDb.bookChapterDao.deleteByBook(book.bookUrl);
      await appDb.bookChapterDao.insertChapter(chaptersList: toc);

      // 更新书籍的目录URL
      if (!book.isLocal && toc.isNotEmpty) {
        book.tocUrl = toc.first.url;
        await appDb.bookDao.updateBook(book: book);
      }

      return returnData.setData(toc);
    } catch (e) {
      return returnData.setErrorMsg(e.toString());
    }
  }

  /// 获取目录
  ///
  /// 对应原项目 Line 159-170:
  static Future<ReturnData> getChapterList(
    Map<String, List<String>> parameters,
  ) async {
    final bookUrl = parameters['url']?.firstOrNull;
    final returnData = ReturnData();

    if (bookUrl == null || bookUrl.isEmpty) {
      return returnData.setErrorMsg(AppI18n.t('param_url_empty_book'));
    }

    final chapterList = await appDb.bookChapterDao.getChapterList(bookUrl);

    if (chapterList.isEmpty) {
      // 目录为空，尝试刷新
      return await refreshToc(parameters);
    }

    return returnData.setData(chapterList);
  }

  /// 获取正文
  ///
  /// 对应原项目 Line 175-223:
  static Future<ReturnData> getBookContent(
    Map<String, List<String>> parameters,
  ) async {
    final bookUrl = parameters['url']?.firstOrNull;
    final index = int.tryParse(parameters['index']?.firstOrNull ?? '');
    final returnData = ReturnData();

    if (bookUrl == null || bookUrl.isEmpty) {
      return returnData.setErrorMsg(AppI18n.t('param_url_empty_book'));
    }

    if (index == null) {
      return returnData.setErrorMsg(AppI18n.t('param_index_empty'));
    }

    final book = await appDb.bookDao.getBook(bookUrl);

    // 等待章节加载（最多 30 秒）
    BookChapter? chapter;
    var wait = 0;
    while (chapter == null && wait < 30) {
      chapter = await appDb.bookChapterDao.getChapterByIndex(bookUrl, index);
      if (chapter == null) {
        await Future.delayed(const Duration(seconds: 1));
        wait++;
      }
    }

    if (book == null || chapter == null) {
      return returnData.setErrorMsg(AppI18n.t('not_found'));
    }

    // 1. 从缓存获取内容（对应原项目 Line 199）
    String? content = await BookHelp.getContent(book, chapter);

    if (content != null) {
      // 2. 使用 ContentProcessor 处理内容（对应原项目 Line 200-206）
      final contentProcessor = await ContentProcessor.getAsync(book);
      final processedContent = await contentProcessor.getContent(
        book,
        chapter,
        content,
        includeTitle: false,
      );

      // 3. 返回处理后的内容（toString() 对应原项目 Line 204）
      return returnData.setData(processedContent.toString());
    }

    // 4. 如果缓存中没有，尝试从网络获取（对应原项目 Line 208-221）
    final bookSource = await appDb.bookSourceDao.getBookSource(book.origin);
    if (bookSource == null) {
      return returnData.setErrorMsg(AppI18n.t('book_source_not_found'));
    }

    try {
      // 5. 从网络获取内容并处理
      final webContent = await WebBook.getContentAwait(
        bookSource,
        book,
        chapter,
      );
      final contentProcessor = await ContentProcessor.getAsync(book);
      final processedContent = await contentProcessor.getContent(
        book,
        chapter,
        webContent,
        includeTitle: false,
      );

      returnData.setData(processedContent.toString());
    } catch (e) {
      returnData.setErrorMsg(e.toString());
    }

    return returnData;
  }

  /// 保存书籍
  ///
  /// 对应原项目 Line 228-236:
  static Future<ReturnData> saveBook(String? postData) async {
    final returnData = ReturnData();

    if (postData == null || postData.isEmpty) {
      return returnData.setErrorMsg(AppI18n.t('data_can_not_be_empty'));
    }

    try {
      final book = JsonUtils.fromJson<Book>(postData, Book.fromJson);
      if (book == null) {
        return returnData.setErrorMsg(AppI18n.t('wrong_format'));
      }

      // WebDAV 同步功能（对应原项目 Line 231: AppWebDav.uploadBookProgress(book)）
      try {
        await AppWebDav.uploadBookProgress(book);
      } catch (e) {
        // WebDAV 上传失败不影响本地保存（原项目使用 printOnDebug）
      }

      // 保存书籍（对应原项目 Line 232: book.save()）
      await appDb.bookDao.insertBook(book: book);

      return returnData.setData('');
    } catch (e) {
      return returnData.setErrorMsg(AppI18n.tFormat('save_failed', [e]));
    }
  }

  /// 删除书籍
  ///
  /// 对应原项目 Line 241-248:
  static Future<ReturnData> deleteBook(String? postData) async {
    final returnData = ReturnData();

    if (postData == null || postData.isEmpty) {
      return returnData.setErrorMsg(AppI18n.t('data_can_not_be_empty'));
    }

    try {
      final book = JsonUtils.fromJson<Book>(postData, Book.fromJson);
      if (book == null) {
        return returnData.setErrorMsg(AppI18n.t('wrong_format'));
      }

      // 删除书籍（包含章节、书签等）
      await book.delete();

      return returnData.setData('');
    } catch (e) {
      return returnData.setErrorMsg(AppI18n.tFormat('delete_failed', [e]));
    }
  }

  /// 保存进度
  ///
  /// 对应原项目 Line 253-278:
  static Future<ReturnData> saveBookProgress(String? postData) async {
    final returnData = ReturnData();

    if (postData == null || postData.isEmpty) {
      return returnData.setErrorMsg(AppI18n.t('data_can_not_be_empty'));
    }

    try {
      final bookProgress = JsonUtils.fromJson<BookProgress>(
        postData,
        BookProgress.fromJson,
      );
      if (bookProgress == null) {
        return returnData.setErrorMsg(AppI18n.t('wrong_format'));
      }

      final book = await appDb.bookDao.getBookByNameAuthor(
        bookProgress.name,
        bookProgress.author,
      );

      if (book == null) {
        return returnData.setErrorMsg(AppI18n.t('book_not_found'));
      }

      // 更新进度（对应原项目 Line 259-262）
      book.durChapterIndex = bookProgress.durChapterIndex;
      book.durChapterPos = bookProgress.durChapterPos;
      book.durChapterTitle = bookProgress.durChapterTitle;
      book.durChapterTime = bookProgress.durChapterTime;

      // WebDAV 同步功能（对应原项目 Line 263-265）
      try {
        await AppWebDav.uploadBookProgressWithCallback(
          bookProgress,
          onSuccess: () {
            book.syncTime = DateTime.now().millisecondsSinceEpoch;
          },
        );
      } catch (e) {
        // WebDAV 上传失败不影响本地保存
        // 如果 WebDAV 失败，仍然更新 syncTime
        book.syncTime = DateTime.now().millisecondsSinceEpoch;
      }

      await appDb.bookDao.updateBook(book: book);

      // ReadBook 进度更新（对应原项目 Line 267-273）
      // 如果当前正在阅读同一本书，则更新 webBookProgress
      try {
        // 必须使用全局容器：此处若另起 ProviderContainer()，会得到一个全新的、
        // 状态为初始值的 ReadBookNotifier（state.book == null），下面的同名判断
        // 恒为 false，这段同步逻辑等于静默失效。
        final readBookState = appContainer.read(readBookProvider);
        final readBookNotifier = appContainer.read(readBookProvider.notifier);

        if (readBookState.book?.name == bookProgress.name &&
            readBookState.book?.author == bookProgress.author) {
          readBookNotifier.setWebBookProgress(bookProgress);
        }
      } catch (e) {
        // ReadBook 更新失败不影响本地保存（原项目使用 printOnDebug）
      }

      return returnData.setData('');
    } catch (e) {
      return returnData.setErrorMsg(AppI18n.tFormat('save_progress_failed', [e]));
    }
  }

  /// 添加本地书籍
  ///
  /// 对应原项目 Line 283-302:
  static Future<ReturnData> addLocalBook(
    Map<String, List<String>> parameters,
    Map<String, String> files,
  ) async {
    final fileName = parameters['fileName']?.firstOrNull;
    final fileData = files['fileData'];
    if (fileData == null) {
      final returnData = ReturnData();
      return returnData.setErrorMsg(AppI18n.t('file_data_empty'));
    }
    // 旧调用方按字符串传递：无损还原为字节（charCode 即原字节值）
    return addLocalBookFromBytes(fileName, fileData.codeUnits);
  }

  /// WiFi 传书单个文件上限（200MB）
  ///
  /// 上传走内存缓冲：无上限时一个超大文件即可耗尽内存。
  static const int maxUploadBytes = 200 * 1024 * 1024;

  /// 上传体积是否超限（纯函数，便于单测；避免为测试分配 200MB）
  static bool isUploadTooLarge(int byteLength) =>
      byteLength > maxUploadBytes;

  /// 从原始字节导入本地书籍（WiFi 传书 / Web 上传）
  ///
  /// 直接透传字节流，避免 `String.fromCharCodes` 往返造成的内存翻倍
  /// 与二进制内容被误解码的风险（epub/zip 等非文本文件必须按字节写盘）。
  static Future<ReturnData> addLocalBookFromBytes(
    String? fileName,
    List<int>? fileBytes,
  ) async {
    final returnData = ReturnData();

    if (fileName == null || fileName.isEmpty) {
      return returnData.setErrorMsg(AppI18n.t('file_name_empty'));
    }
    if (fileBytes == null || fileBytes.isEmpty) {
      return returnData.setErrorMsg(AppI18n.t('file_data_empty'));
    }
    if (isUploadTooLarge(fileBytes.length)) {
      return returnData.setErrorMsg(AppI18n.t('web_upload_too_large'));
    }

    try {
      // 本地书籍导入（对应原项目 Line 293-294）
      final uri = await LocalBookUtils.saveBookFile(
        Stream<List<int>>.fromIterable([fileBytes]),
        fileName,
      );
      await LocalBookUtils.importFile(uri);
      return returnData.setData(true);
    } catch (e) {
      // Flutter 中没有 SecurityException，统一处理
      return returnData.setErrorMsg(AppI18n.tFormat('save_book_error', [e]));
    }
  }

  /// 保存 Web 阅读配置
  ///
  /// 对应原项目 Line 307-313:
  static ReturnData saveWebReadConfig(String? postData) {
    final returnData = ReturnData();

    if (postData != null && postData.isNotEmpty) {
      final cacheManager = CacheManager();
      cacheManager.put('webReadConfig', postData);
    } else {
      final cacheManager = CacheManager();
      cacheManager.delete('webReadConfig');
    }

    return returnData.setData('');
  }

  /// 获取 Web 阅读配置
  ///
  /// 对应原项目 Line 318-323:
  static ReturnData getWebReadConfig() {
    final returnData = ReturnData();
    final cacheManager = CacheManager();
    // 对应原项目: CacheManager.get("webReadConfig") ?: return setErrorMsg("没有配置")
    final data = cacheManager.get('webReadConfig');

    // CacheManager.get 返回 null 表示没有配置（对应原项目 ?: elvis 操作符）
    if (data == null || data.isEmpty) {
      return returnData.setErrorMsg(AppI18n.t('no_config'));
    }

    return returnData.setData(data);
  }
}
