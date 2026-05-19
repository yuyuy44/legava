import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart'; // ProviderContainer

import '../../data/app_database.dart';
import '../../data/entities/book.dart';
import '../../data/entities/book_chapter.dart';
import '../../data/entities/book_progress.dart';
// Book扩展方法（isLocal）
import '../../helpers/book/book_help.dart'; // BookHelp
import '../../helpers/book/content_processor.dart'; // ContentProcessor
import '../../helpers/cache_manager.dart';
import '../../helpers/config/app_config.dart';
import '../../helpers/app_webdav.dart'; // AppWebDav
import '../../models/local_book/local_book.dart'; // LocalBook
import '../../models/read_book.dart'; // ReadBook - Riverpod Provider
// import '../../models/read_book.dart'; // ReadBook - 需要 Riverpod ref 访问
import '../../models/web_book/web_book.dart'; // WebBook
import '../../utils/json_utils.dart';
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
  /// ```kotlin
  /// val bookshelf: ReturnData
  ///     get() {
  ///         val books = appDb.bookDao.all
  ///         ...
  ///         val data = when (AppConfig.bookshelfSort) {
  ///             1 -> books.sortedByDescending { it.latestChapterTime }
  ///             2 -> books.sortedWith { o1, o2 -> o1.name.cnCompare(o2.name) }
  ///             3 -> books.sortedBy { it.order }
  ///             else -> books.sortedByDescending { it.durChapterTime }
  ///         }
  ///         returnData.setData(data)
  ///     }
  /// ```
  static Future<ReturnData> get bookshelf async {
    final books = await appDb.bookDao.getAll();
    final returnData = ReturnData();

    if (books.isEmpty) {
      return returnData.setErrorMsg('还没有添加小说');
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
        // 按书名中文排序
        sortedBooks = books.toList()..sort((a, b) => a.name.compareTo(b.name));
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
  /// ```kotlin
  /// fun getCover(parameters: Map<String, List<String>>): ReturnData {
  ///     val coverPath = parameters["path"]?.firstOrNull()
  ///     val ftBitmap = ImageLoader.loadBitmap(appCtx, coverPath)
  ///         .override(84, 112)
  ///         .centerCrop()
  ///         .submit()
  ///     return try {
  ///         returnData.setData(ftBitmap.get(3, TimeUnit.SECONDS))
  ///     } catch (e: Exception) {
  ///         // 返回默认封面
  ///     }
  /// }
  /// ```
  ///
  /// **注意**：Flutter 中图片处理与 Android 不同，此方法简化为返回封面路径
  static ReturnData getCover(Map<String, List<String>> parameters) {
    final returnData = ReturnData();
    final coverPath = parameters['path']?.firstOrNull;

    if (coverPath == null || coverPath.isEmpty) {
      return returnData.setErrorMsg('封面路径为空');
    }

    // Flutter 优化实现：返回封面文件路径
    // 原项目使用 Glide 加载并缓存 Bitmap
    // Flutter 需要使用 Image.file 或 Image.network
    final file = File(coverPath);
    if (file.existsSync()) {
      return returnData.setData(coverPath);
    } else {
      return returnData.setErrorMsg('封面文件不存在: $coverPath');
    }
  }

  /// 获取正文图片
  ///
  /// 对应原项目 Line 99-117:
  /// ```kotlin
  /// fun getImg(parameters: Map<String, List<String>>): ReturnData {
  ///     val bookUrl = parameters["url"]?.firstOrNull()
  ///     val src = parameters["path"]?.firstOrNull()
  ///     val width = parameters["width"]?.firstOrNull()?.toInt() ?: 640
  ///     ...
  ///     val bitmap = runBlocking {
  ///         ImageProvider.cacheImage(book, src, bookSource)
  ///         ImageProvider.getImage(book, src, width)
  ///     }
  ///     return returnData.setData(bitmap)
  /// }
  /// ```
  ///
  /// **注意**：Flutter 中图片处理不同，简化为返回图片路径
  static ReturnData getImg(Map<String, List<String>> parameters) {
    final returnData = ReturnData();
    final bookUrl = parameters['url']?.firstOrNull;
    if (bookUrl == null || bookUrl.isEmpty) {
      return returnData.setErrorMsg('bookUrl为空');
    }

    final src = parameters['path']?.firstOrNull;
    if (src == null || src.isEmpty) {
      return returnData.setErrorMsg('图片链接为空');
    }

    // Flutter 优化实现：返回图片 URL
    // 原项目使用 ImageProvider 缓存和加载图片
    // Flutter 需要使用 cached_network_image 或类似库
    return returnData.setData(src);
  }

  /// 更新目录
  ///
  /// 对应原项目 Line 122-153:
  /// ```kotlin
  /// fun refreshToc(parameters: Map<String, List<String>>): ReturnData {
  ///     val bookUrl = parameters["url"]?.firstOrNull()
  ///     val book = appDb.bookDao.getBook(bookUrl)
  ///     if (book.isLocal) {
  ///         val toc = LocalBook.getChapterList(book)
  ///         ...
  ///     } else {
  ///         val bookSource = appDb.bookSourceDao.getBookSource(book.origin)
  ///         val toc = runBlocking {
  ///             if (book.tocUrl.isBlank()) {
  ///                 WebBook.getBookInfoAwait(bookSource, book)
  ///             }
  ///             WebBook.getChapterListAwait(bookSource, book).getOrThrow()
  ///         }
  ///         ...
  ///     }
  /// }
  /// ```
  static Future<ReturnData> refreshToc(
    Map<String, List<String>> parameters,
  ) async {
    final returnData = ReturnData();
    final bookUrl = parameters['url']?.firstOrNull;

    if (bookUrl == null || bookUrl.isEmpty) {
      return returnData.setErrorMsg('参数url不能为空，请指定书籍地址');
    }

    final book = await appDb.bookDao.getBook(bookUrl);
    if (book == null) {
      return returnData.setErrorMsg('未在数据库找到对应书籍，请先添加');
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
          return returnData.setErrorMsg('未找到书源: ${book.origin}');
        }

        // 如果 tocUrl 为空，先获取书籍信息
        if (book.tocUrl.isEmpty) {
          await WebBook.getBookInfoAwait(bookSource, book);
        }

        // 获取章节列表
        toc = await WebBook.getChapterListAwait(bookSource, book);
      }

      if (toc.isEmpty) {
        return returnData.setErrorMsg('目录为空');
      }

      // 删除旧目录并插入新目录（对应原项目 Line 178-180）
      await appDb.bookChapterDao.deleteByBook(book.bookUrl);
      await appDb.bookChapterDao.insertBatch(toc);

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
  /// ```kotlin
  /// fun getChapterList(parameters: Map<String, List<String>>): ReturnData {
  ///     val bookUrl = parameters["url"]?.firstOrNull()
  ///     val chapterList = appDb.bookChapterDao.getChapterList(bookUrl)
  ///     if (chapterList.isEmpty()) {
  ///         return refreshToc(parameters)
  ///     }
  ///     return returnData.setData(chapterList)
  /// }
  /// ```
  static Future<ReturnData> getChapterList(
    Map<String, List<String>> parameters,
  ) async {
    final bookUrl = parameters['url']?.firstOrNull;
    final returnData = ReturnData();

    if (bookUrl == null || bookUrl.isEmpty) {
      return returnData.setErrorMsg('参数url不能为空，请指定书籍地址');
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
  /// ```kotlin
  /// fun getBookContent(parameters: Map<String, List<String>>): ReturnData {
  ///     val bookUrl = parameters["url"]?.firstOrNull()
  ///     val index = parameters["index"]?.firstOrNull()?.toInt()
  ///     ...
  ///     val book = appDb.bookDao.getBook(bookUrl)
  ///     val chapter = runBlocking {
  ///         var chapter = appDb.bookChapterDao.getChapter(bookUrl, index)
  ///         var wait = 0
  ///         while (chapter == null && wait < 30) {
  ///             delay(1000)
  ///             chapter = appDb.bookChapterDao.getChapter(bookUrl, index)
  ///             wait++
  ///         }
  ///         chapter
  ///     }
  ///     ...
  ///     var content: String? = BookHelp.getContent(book, chapter)
  ///     if (content != null) {
  ///         val contentProcessor = ContentProcessor.get(book.name, book.origin)
  ///         content = runBlocking {
  ///             contentProcessor.getContent(book, chapter, content, includeTitle = false)
  ///                 .toString()
  ///         }
  ///         return returnData.setData(content)
  ///     }
  ///     ...
  /// }
  /// ```
  static Future<ReturnData> getBookContent(
    Map<String, List<String>> parameters,
  ) async {
    final bookUrl = parameters['url']?.firstOrNull;
    final index = int.tryParse(parameters['index']?.firstOrNull ?? '');
    final returnData = ReturnData();

    if (bookUrl == null || bookUrl.isEmpty) {
      return returnData.setErrorMsg('参数url不能为空，请指定书籍地址');
    }

    if (index == null) {
      return returnData.setErrorMsg('参数index不能为空, 请指定目录序号');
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
      return returnData.setErrorMsg('未找到');
    }

    // 1. 从缓存获取内容（对应原项目 Line 199）
    String? content = await BookHelp.getContent(book, chapter);

    if (content != null) {
      // 2. 使用 ContentProcessor 处理内容（对应原项目 Line 200-206）
      final contentProcessor = ContentProcessor.get(book);
      final processedContent = contentProcessor.getContent(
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
      return returnData.setErrorMsg('未找到书源');
    }

    try {
      // 5. 从网络获取内容并处理
      final webContent = await WebBook.getContentAwait(
        bookSource,
        book,
        chapter,
      );
      final contentProcessor = ContentProcessor.get(book);
      final processedContent = contentProcessor.getContent(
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
  /// ```kotlin
  /// suspend fun saveBook(postData: String?): ReturnData {
  ///     GSON.fromJsonObject<Book>(postData).getOrNull()?.let { book ->
  ///         AppWebDav.uploadBookProgress(book)
  ///         book.save()
  ///         return returnData.setData("")
  ///     }
  ///     return returnData.setErrorMsg("格式不对")
  /// }
  /// ```
  static Future<ReturnData> saveBook(String? postData) async {
    final returnData = ReturnData();

    if (postData == null || postData.isEmpty) {
      return returnData.setErrorMsg('数据不能为空');
    }

    try {
      final book = JsonUtils.fromJson<Book>(postData, Book.fromJson);
      if (book == null) {
        return returnData.setErrorMsg('格式不对');
      }

      // WebDAV 同步功能（对应原项目 Line 231: AppWebDav.uploadBookProgress(book)）
      try {
        await AppWebDav.uploadBookProgress(book);
      } catch (e) {
        // WebDAV 上传失败不影响本地保存，仅记录错误
        print('WebDAV 同步失败: $e');
      }

      // 保存书籍（对应原项目 Line 232: book.save()）
      await appDb.bookDao.insertBook(book: book);

      return returnData.setData('');
    } catch (e) {
      return returnData.setErrorMsg('保存失败: ${e.toString()}');
    }
  }

  /// 删除书籍
  ///
  /// 对应原项目 Line 241-248:
  /// ```kotlin
  /// fun deleteBook(postData: String?): ReturnData {
  ///     GSON.fromJsonObject<Book>(postData).getOrNull()?.let { book ->
  ///         book.delete()
  ///         return returnData.setData("")
  ///     }
  ///     return returnData.setErrorMsg("格式不对")
  /// }
  /// ```
  static Future<ReturnData> deleteBook(String? postData) async {
    final returnData = ReturnData();

    if (postData == null || postData.isEmpty) {
      return returnData.setErrorMsg('数据不能为空');
    }

    try {
      final book = JsonUtils.fromJson<Book>(postData, Book.fromJson);
      if (book == null) {
        return returnData.setErrorMsg('格式不对');
      }

      // 删除书籍（包含章节、书签等）
      await book.delete();

      return returnData.setData('');
    } catch (e) {
      return returnData.setErrorMsg('删除失败: ${e.toString()}');
    }
  }

  /// 保存进度
  ///
  /// 对应原项目 Line 253-278:
  /// ```kotlin
  /// suspend fun saveBookProgress(postData: String?): ReturnData {
  ///     GSON.fromJsonObject<BookProgress>(postData)
  ///         .onFailure { it.printOnDebug() }
  ///         .getOrNull()?.let { bookProgress ->
  ///             appDb.bookDao.getBook(bookProgress.name, bookProgress.author)?.let { book ->
  ///                 book.durChapterIndex = bookProgress.durChapterIndex
  ///                 book.durChapterPos = bookProgress.durChapterPos
  ///                 book.durChapterTitle = bookProgress.durChapterTitle
  ///                 book.durChapterTime = bookProgress.durChapterTime
  ///                 AppWebDav.uploadBookProgress(bookProgress) {
  ///                     book.syncTime = System.currentTimeMillis()
  ///                 }
  ///                 appDb.bookDao.update(book)
  ///                 ReadBook.book?.let {
  ///                     if (it.name == bookProgress.name && it.author == bookProgress.author) {
  ///                         ReadBook.webBookProgress = bookProgress
  ///                     }
  ///                 }
  ///                 return returnData.setData("")
  ///             }
  ///         }
  ///     return returnData.setErrorMsg("格式不对")
  /// }
  /// ```
  static Future<ReturnData> saveBookProgress(String? postData) async {
    final returnData = ReturnData();

    if (postData == null || postData.isEmpty) {
      return returnData.setErrorMsg('数据不能为空');
    }

    try {
      final bookProgress = JsonUtils.fromJson<BookProgress>(
        postData,
        BookProgress.fromJson,
      );
      if (bookProgress == null) {
        return returnData.setErrorMsg('格式不对');
      }

      final book = await appDb.bookDao.getBookByNameAndAuthor(
        bookProgress.name,
        bookProgress.author,
      );

      if (book == null) {
        return returnData.setErrorMsg('未找到书籍');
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
        // WebDAV 上传失败不影响本地保存，仅记录错误
        print('WebDAV 同步失败: $e');
        // 如果 WebDAV 失败，仍然更新 syncTime
        book.syncTime = DateTime.now().millisecondsSinceEpoch;
      }

      await appDb.bookDao.updateBook(book: book);

      // ReadBook 进度更新（对应原项目 Line 267-273）
      // 如果当前正在阅读同一本书，则更新 webBookProgress
      try {
        // 创建 ProviderContainer 实例来访问 Riverpod Provider
        final container = ProviderContainer();
        final readBookState = container.read(readBookProvider);
        final readBookNotifier = container.read(readBookProvider.notifier);

        if (readBookState.book?.name == bookProgress.name &&
            readBookState.book?.author == bookProgress.author) {
          readBookNotifier.setWebBookProgress(bookProgress);
        }

        // 释放容器
        container.dispose();
      } catch (e) {
        // ReadBook 更新失败不影响本地保存，仅记录错误
        print('ReadBook 进度更新失败: $e');
      }

      return returnData.setData('');
    } catch (e) {
      return returnData.setErrorMsg('保存进度失败: ${e.toString()}');
    }
  }

  /// 添加本地书籍
  ///
  /// 对应原项目 Line 283-302:
  /// ```kotlin
  /// fun addLocalBook(
  ///     parameters: Map<String, List<String>>,
  ///     files: Map<String, String>
  /// ): ReturnData {
  ///     val fileName = parameters["fileName"]?.firstOrNull()
  ///     val fileData = files["fileData"]
  ///     kotlin.runCatching {
  ///         val uri = LocalBook.saveBookFile(File(fileData).inputStream(), fileName)
  ///         LocalBook.importFile(uri)
  ///     }.onFailure {
  ///         return when (it) {
  ///             is SecurityException -> returnData.setErrorMsg("需重新设置书籍保存位置!")
  ///             else -> returnData.setErrorMsg("保存书籍错误\n${it.localizedMessage}")
  ///         }
  ///     }
  ///     return returnData.setData(true)
  /// }
  /// ```
  static Future<ReturnData> addLocalBook(
    Map<String, List<String>> parameters,
    Map<String, String> files,
  ) async {
    final returnData = ReturnData();

    final fileName = parameters['fileName']?.firstOrNull;
    if (fileName == null || fileName.isEmpty) {
      return returnData.setErrorMsg('fileName 不能为空');
    }

    final fileData = files['fileData'];
    if (fileData == null || fileData.isEmpty) {
      return returnData.setErrorMsg('fileData 不能为空');
    }

    try {
      // 本地书籍导入（对应原项目 Line 293-294）
      // 将字符串转换为字节流
      final fileBytes = fileData.codeUnits;
      final fileStream = Stream<List<int>>.fromIterable([fileBytes]);

      final uri = await LocalBookUtils.saveBookFile(fileStream, fileName);
      await LocalBookUtils.importFile(uri);

      return returnData.setData(true);
    } catch (e) {
      // Flutter 中没有 SecurityException，统一处理
      return returnData.setErrorMsg('保存书籍错误\n${e.toString()}');
    }
  }

  /// 保存 Web 阅读配置
  ///
  /// 对应原项目 Line 307-313:
  /// ```kotlin
  /// fun saveWebReadConfig(postData: String?): ReturnData {
  ///     postData?.let {
  ///         CacheManager.put("webReadConfig", postData)
  ///     } ?: CacheManager.delete("webReadConfig")
  ///     return returnData.setData("")
  /// }
  /// ```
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
  /// ```kotlin
  /// fun getWebReadConfig(): ReturnData {
  ///     val data = CacheManager.get("webReadConfig")
  ///         ?: return returnData.setErrorMsg("没有配置")
  ///     return returnData.setData(data)
  /// }
  /// ```
  static ReturnData getWebReadConfig() {
    final returnData = ReturnData();
    final cacheManager = CacheManager();
    final data = cacheManager.get('webReadConfig');

    // CacheManager.get 返回空字符串表示没有配置（对应原项目 Line 319-320）
    if (data.isEmpty) {
      return returnData.setErrorMsg('没有配置');
    }

    return returnData.setData(data);
  }
}
