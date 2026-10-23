/// 书籍帮助类 - 对应原 Android 项目的 help/book/BookHelp.kt
///
/// 负责书籍内容的保存、图片下载等功能
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data'; // Uint8List
import 'package:legava/data/app_database.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:crypto/crypto.dart';
import 'package:archive/archive_io.dart'; // ZIP解压支持
import 'dart:convert';
import 'package:legava/constants/app_log.dart';
import '../../data/entities/book.dart';
import '../../data/entities/book_chapter.dart';
import '../../data/entities/book_source.dart';
import '../../models/analyze_rule/analyze_url.dart';
import '../../utils/network_utils.dart';
import '../../utils/url_utils.dart'; // UrlUtils
import '../../utils/image_utils.dart'; // ImageUtils
import '../../utils/string_utils.dart'; // StringUtils
// ArchiveUtils
import '../../constants/event_bus.dart'; // EventBus, postEvent
import '../../constants/app_pattern.dart'; // AppPattern
import '../../helpers/config/app_config.dart'; // AppConfig
import 'content_processor.dart'; // ContentProcessor
import '../../view_models/local_book.dart'; // LocalBookUtils

/// 书籍帮助类
class BookHelp {
  // ==================== 单例模式 ====================
  static final BookHelp _instance = BookHelp._internal();
  factory BookHelp() => _instance;
  BookHelp._internal();

  // ==================== 常量定义（对应原项目 companion object）====================

  /// 缓存文件夹名称
  ///
  /// 对应原项目 BookHelp.kt Line 58: `private const val cacheFolderName = "book_cache"`
  static const String cacheFolderName = 'book_cache';

  /// 图片缓存文件夹名称
  ///
  /// 对应原项目 BookHelp.kt Line 59: `private const val cacheImageFolderName = "images"`
  static const String cacheImageFolderName = 'images';

  /// EPUB 缓存文件夹名称
  ///
  /// 对应原项目 BookHelp.kt Line 60: `private const val cacheEpubFolderName = "epub"`
  ///
  /// **关键**: epub 目录与 book_cache **同级**（对应原项目 Line 111: `downloadDir.getFile(cacheEpubFolderName)`），
  /// 不要嵌套在 book_cache 内部。
  static const String cacheEpubFolderName = 'epub';

  // ==================== 正则表达式（对应原项目 by lazy 只编译一次）====================

  /// 空白字符正则（对应原项目 regexA）
  static final RegExp _regexA = RegExp(r'\s');

  /// 章节号匹配模式1: 第X章/节/篇/回/集/话（对应原项目 chapterNamePattern1）
  static final RegExp _chapterNamePattern1 = RegExp(
    r'.*?第([\d零〇一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]+)[章节篇回集话]',
  );

  /// 章节号匹配模式2: 数字+标点（对应原项目 chapterNamePattern2）
  static final RegExp _chapterNamePattern2 = RegExp(
    r'^(?:[\d零〇一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]+[,:、])*([\d零〇一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]+)(?:[,:、]|\.[^\d])',
  );

  /// 章节序号正则（对应原项目 regexB）
  /// 章节序号，排除处于结尾的状况，避免将章节名替换为空字串
  static final RegExp _regexB = RegExp(
    r'^.*?第(?:[\d零〇一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]+)[章节篇回集话](?!$)|^(?:[\d零〇一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]+[,:、])*(?:[\d零〇一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]+)(?:[,:、](?!$)|\.(?=[^\d]))',
  );

  /// 前后附加内容正则（对应原项目 regexC）
  /// 整个章节名都在括号中时只剔除首尾括号，避免将章节名替换为空字串
  static final RegExp _regexC = RegExp(
    r'(?!^)(?:[〖【《〔\[{(][^〖【《〔\[{()〕》】〗\]}]+)?[)〕》】〗\]}]$|^[〖【《〔\[{(](?:[^〖【《〔\[{()〕》】〗\]}]+[〕》】〗\]})])?(?!$)',
  );

  /// 非字母数字中日韩文字正则（对应原项目 regexOther）
  /// 所有非字母数字中日韩文字 CJK区+扩展A-F区
  static final RegExp _regexOther = RegExp(
    r'[^\w\u4E00-\u9FEF〇\u3400-\u4DBF\u20000-\u2A6DF\u2A700-\u2EBEF]',
  );

  // ==================== 并发控制 ====================

  /// 正在下载的图片Map（防止重复下载）
  static final Map<String, Completer<void>> _downloadingImages = {};

  // ==================== 缓存清理 ====================

  /// 清除所有缓存（对应原项目 BookHelp.clearCache Line 65-69）
  ///
  /// 对齐原项目 FileUtils.delete 内部处理异常的行为,此处记录日志而非吞掉异常。
  static Future<void> clearCache() async {
    try {
      final appDocDir = await getApplicationDocumentsDirectory();
      final cacheDir = Directory(
        path.join(appDocDir.path, 'legado', cacheFolderName),
      );

      if (await cacheDir.exists()) {
        await cacheDir.delete(recursive: true);
      }
    } catch (e) {
      AppLog().put('清除所有缓存失败', error: e);
    }
  }

  // ==================== 内容保存 ====================

  /// 章节正文缓存版本令牌（对应上游 `ContentSaveToken`）
  ///
  /// 请求正文前记下版本号，写回时若版本已变（别的任务先写入了），
  /// 本次写入作废并返回 false，调用方据此抛「正文缓存已更新,请重试」，
  /// 避免两路下载相互覆盖、静默丢正文。
  static final Map<String, int> _contentSaveVersions = <String, int>{};

  static String _contentSaveKey(String bookUrl, int chapterIndex) =>
      '$bookUrl|$chapterIndex';

  /// 取当前版本令牌（对应上游 `contentSaveToken`）
  static ContentSaveToken contentSaveToken(Book book, BookChapter chapter) {
    return ContentSaveToken(
      book.bookUrl,
      chapter.index,
      _contentSaveVersions[_contentSaveKey(book.bookUrl, chapter.index)] ?? 0,
    );
  }

  /// 令牌是否仍是最新（对应上游 `isContentSaveCurrent`）
  static bool isContentSaveCurrent(ContentSaveToken token) {
    return (_contentSaveVersions[_contentSaveKey(
              token.bookUrl,
              token.chapterIndex,
            )] ??
            0) ==
        token.version;
  }

  /// 保存章节内容（对应原项目 saveContent）
  ///
  /// [bookSource] 书源对象
  /// [book] 书籍对象
  /// [bookChapter] 章节对象
  /// [content] 章节内容
  /// [token] 请求正文时取的版本令牌；版本已变则不写入并返回 false
  ///
  /// 返回 false 只代表「没写进去」：既可能是版本过期，也可能是写文件失败，
  /// 调用方用 [isContentSaveCurrent] 区分。
  static Future<bool> saveContent(
    BookSource bookSource,
    Book book,
    BookChapter bookChapter,
    String content, {
    ContentSaveToken? token,
  }) async {
    // 对应上游 writeIfCurrent：版本不一致就不写
    if (token != null && !isContentSaveCurrent(token)) {
      return false;
    }
    try {
      // 1. 保存文本
      await saveText(book, bookChapter, content);

      // 2. 推进版本：让其它持有旧令牌的写入失效
      final key = _contentSaveKey(book.bookUrl, bookChapter.index);
      _contentSaveVersions[key] = (_contentSaveVersions[key] ?? 0) + 1;

      // 3. 发送事件总线通知（对应原项目 Line 169: postEvent(EventBus.SAVE_CONTENT, Pair(book, bookChapter))）
      postEvent(EventBus.saveContent, {'book': book, 'chapter': bookChapter});
      return true;
    } catch (e) {
      // 对应原项目: AppLog.put("保存正文失败 ${book.name} ${bookChapter.title}", e)
      AppLog().put('保存正文失败 ${book.name} ${bookChapter.title}', error: e);
      return false;
    }
  }

  /// 保存文本内容（对应原项目 saveText）
  ///
  /// [book] 书籍对象
  /// [bookChapter] 章节对象
  /// [content] 章节内容
  ///
  /// 对齐原项目:无 try-catch,异常向上传播到 saveContent() 由其记录日志。
  static Future<void> saveText(
    Book book,
    BookChapter bookChapter,
    String content,
  ) async {
    if (content.isEmpty) return;

    final appDocDir = await getApplicationDocumentsDirectory();

    // 构建文件路径
    final textFile = File(
      path.join(
        appDocDir.path,
        'legado',
        cacheFolderName,
        _getBookFolderName(book),
        bookChapter.getFileName(),
      ),
    );

    // 创建目录（如果不存在）
    await textFile.parent.create(recursive: true);

    // 写入文本内容
    await textFile.writeAsString(content, flush: true);

    // 如果是在线TXT且需要统计字数（对应原项目 Line 189-193）
    if (book.isOnLineTxt && AppConfig().tocCountWords) {
      final wordCount = StringUtils.wordCountFormat(content.length);
      bookChapter.wordCount = wordCount;

      // 更新数据库（对应原项目 Line 192: appDb.bookChapterDao.upWordCount）
      await appDb.bookChapterDao.upWordCount(
        bookChapter.bookUrl,
        bookChapter.url,
        wordCount,
      );
    }
  }

  // ==================== 缓存管理 ====================

  /// 清除指定书籍的缓存（对应原项目 clearCache(book: Book)）
  ///
  /// [book] 书籍对象
  ///
  /// 对齐原项目 FileUtils.delete 内部处理异常的行为,此处记录日志而非吞掉异常。
  static Future<void> clearCacheByBook(Book book) async {
    try {
      final appDocDir = await getApplicationDocumentsDirectory();
      final bookCacheDir = Directory(
        path.join(
          appDocDir.path,
          'legado',
          cacheFolderName,
          _getBookFolderName(book),
        ),
      );

      if (await bookCacheDir.exists()) {
        await bookCacheDir.delete(recursive: true);
      }
    } catch (e) {
      AppLog().put('清除书籍缓存失败 ${book.name}', error: e);
    }
  }

  /// 更新缓存文件夹名称（对应原项目 updateCacheFolder）
  ///
  /// 当书籍改名时，需要移动缓存文件夹
  ///
  /// [oldBook] 旧书籍对象
  /// [newBook] 新书籍对象
  ///
  /// 对齐原项目 FileUtils.move 内部处理异常的行为,此处记录日志而非吞掉异常。
  static Future<void> updateCacheFolder(Book oldBook, Book newBook) async {
    try {
      // 对应原项目: 使用 getFolderNameNoCache() 而非 getFolderName()
      // 因为书籍改名后缓存还是旧值，需要不使用缓存重新计算
      final oldFolderName = oldBook.getFolderNameNoCache();
      final newFolderName = newBook.getFolderNameNoCache();

      if (oldFolderName == newFolderName) {
        return; // 文件夹名未变化
      }

      final appDocDir = await getApplicationDocumentsDirectory();
      final oldDir = Directory(
        path.join(appDocDir.path, 'legado', cacheFolderName, oldFolderName),
      );
      final newDir = Directory(
        path.join(appDocDir.path, 'legado', cacheFolderName, newFolderName),
      );

      if (await oldDir.exists()) {
        // 移动文件夹
        await oldDir.rename(newDir.path);
      }
    } catch (e) {
      AppLog().put('更新缓存文件夹失败 ${oldBook.name}', error: e);
    }
  }

  /// 获取章节文件列表（对应原项目 getChapterFiles）
  ///
  /// [book] 书籍对象
  ///
  /// 返回: 章节文件名集合
  ///
  /// 对齐原项目:无 try-catch,先检查目录存在再列出文件。
  static Future<Set<String>> getChapterFiles(Book book) async {
    final fileNames = <String>{};

    // TXT本地书不需要缓存
    if (book.isLocalTxt) {
      return fileNames;
    }

    final appDocDir = await getApplicationDocumentsDirectory();
    final chapterDir = Directory(
      path.join(
        appDocDir.path,
        'legado',
        cacheFolderName,
        _getBookFolderName(book),
      ),
    );

    if (await chapterDir.exists()) {
      // 对应原项目: fileNames.addAll(it)
      // 原项目使用 File.list() 返回所有条目（包括子目录），不过滤类型
      final files = await chapterDir.list().toList();
      for (final file in files) {
        fileNames.add(file.uri.pathSegments.last);
      }
    }

    return fileNames;
  }

  /// 检测章节是否已下载（对应原项目 hasContent）
  ///
  /// [book] 书籍对象
  /// [bookChapter] 章节对象
  ///
  /// 返回: 是否已下载
  ///
  /// 对齐原项目:无 try-catch,通过 downloadDir.exists() 检查文件存在性。
  static Future<bool> hasContent(Book book, BookChapter bookChapter) async {
    // TXT本地书或卷标题直接返回true
    if (book.isLocalTxt ||
        (bookChapter.isVolume &&
            bookChapter.url.startsWith(bookChapter.title))) {
      return true;
    }

    final appDocDir = await getApplicationDocumentsDirectory();
    final chapterFile = File(
      path.join(
        appDocDir.path,
        'legado',
        cacheFolderName,
        _getBookFolderName(book),
        bookChapter.getFileName(),
      ),
    );

    return await chapterFile.exists();
  }

  /// 检测图片是否下载完整（对应原项目 hasImageContent Line 358-385）
  ///
  /// [book] 书籍对象
  /// [bookChapter] 章节对象
  ///
  /// 返回: 图片内容是否完整
  static Future<bool> hasImageContent(Book book, BookChapter bookChapter) async {
    if (!await hasContent(book, bookChapter)) {
      return false;
    }

    var ret = true;
    final content = await getContent(book, bookChapter);
    if (content != null) {
      // 对齐原项目 BookHelp.kt L366: val matcher = AppPattern.imgPattern.matcher(it)
      for (final match in AppPattern.imgPattern.allMatches(content)) {
        final src = match.group(1);
        if (src != null) {
          final imageFile = await getImage(book, src);
          if (!await imageFile.exists()) {
            ret = false;
            continue;
          }
          // 检查图片文件是否有效（对应原项目 BitmapFactory + SvgUtils 双重检测）
          final bytes = await imageFile.readAsBytes();
          if (!_checkImage(Uint8List.fromList(bytes), filePath: imageFile.path)) {
            ret = false;
            await imageFile.delete();
          }
        }
      }
    }
    return ret;
  }

  /// 读取章节内容（对应原项目 getContent Line 400-421）
  ///
  /// [book] 书籍对象
  /// [bookChapter] 章节对象
  ///
  /// 返回: 章节内容字符串，如果不存在则返回 null
  ///
  /// 对齐原项目:无 try-catch,先检查文件存在再读取。
  static Future<String?> getContent(Book book, BookChapter bookChapter) async {
    final appDocDir = await getApplicationDocumentsDirectory();

    // 1. 检查缓存文件是否存在（对应原项目 Line 401-412）
    final cacheFile = File(
      path.join(
        appDocDir.path,
        'legado',
        cacheFolderName,
        _getBookFolderName(book),
        bookChapter.getFileName(),
      ),
    );

    if (await cacheFile.exists()) {
      final content = await cacheFile.readAsString();
      if (content.isEmpty) {
        return null;
      }
      return content;
    }

    // 2. 如果是本地书籍，从源文件读取（对应原项目 Line 413-419）
    if (book.isLocal) {
      final content = await LocalBookUtils.getContent(book, bookChapter);

      // 如果是 EPUB 格式，保存到缓存（对应原项目 Line 415-417）
      if (content != null && book.isEpub) {
        await saveText(book, bookChapter, content);
      }

      return content;
    }

    // 3. 网络书籍且缓存不存在，返回 null
    return null;
  }

  /// 清理无效图片（对应原项目 clearInvalidImages）
  ///
  /// [book] 书籍对象
  /// [imageNames] 有效图片文件名集合
  ///
  /// 对齐原项目 clearComicCache 的清理逻辑,记录日志而非吞掉异常。
  static Future<void> clearInvalidImages(
    Book book,
    Set<String> imageNames,
  ) async {
    try {
      final appDocDir = await getApplicationDocumentsDirectory();
      final imageDir = Directory(
        path.join(
          appDocDir.path,
          'legado',
          cacheFolderName,
          _getBookFolderName(book),
          cacheImageFolderName,
        ),
      );

      if (await imageDir.exists()) {
        final files = await imageDir.list().toList();
        for (final file in files) {
          if (file is File &&
              !imageNames.contains(file.uri.pathSegments.last)) {
            await file.delete();
          }
        }
      }
    } catch (e) {
      AppLog().put('清理无效图片失败 ${book.name}', error: e);
    }
  }

  // ==================== 图片提取 ====================

  /// 提取章节内容中的所有图片URL（对应原项目 flowImages）
  ///
  /// [chapter] 章节对象
  /// [content] 章节内容
  ///
  /// 返回: 图片URL列表
  static List<String> extractImageUrls(BookChapter chapter, String content) {
    final imageUrls = <String>[];

    // 使用 AppPattern.imgPattern（对应原项目 AppPattern.imgPattern）
    for (final match in AppPattern.imgPattern.allMatches(content)) {
      final src = match.group(1);
      if (src != null && src.isNotEmpty) {
        // 转换为绝对URL（对应原项目 NetworkUtils.getAbsoluteURL）
        final absoluteUrl = NetworkUtils.getAbsoluteURL(chapter.url, src);
        imageUrls.add(absoluteUrl);
      }
    }

    return imageUrls;
  }

  /// 流式提取章节内容中的图片URL（对应原项目 BookHelp.flowImages Line 196-205）
  ///
  /// 使用 Dart async* 生成器惰性提取图片 URL，大数据量时内存占用更低
  /// 对应原项目 Kotlin Flow 的惰性提取机制（flow { emit() }）
  ///
  /// [chapter] 章节对象
  /// [content] 章节内容
  ///
  /// 返回: 图片URL的 Stream（惰性求值，逐条产出）
  static Stream<String> flowImages(BookChapter chapter, String content) async* {
    // 使用 AppPattern.imgPattern（对应原项目 AppPattern.imgPattern）

    // 对应原项目 Kotlin Flow: flow { while(matcher.find()) { emit(mSrc) } }
    // Dart 的 RegExp.allMatches 返回惰性 Iterable，配合 async* + yield 实现逐条产出
    for (final match in AppPattern.imgPattern.allMatches(content)) {
      final src = match.group(1);
      if (src != null && src.isNotEmpty) {
        // 转换为绝对URL（对应原项目 NetworkUtils.getAbsoluteURL）
        yield NetworkUtils.getAbsoluteURL(chapter.url, src);
      }
    }
  }

  // ==================== 图片下载 ====================

  /// 批量保存图片（对应原项目 saveImages）
  ///
  /// [bookSource] 书源对象
  /// [book] 书籍对象
  /// [chapter] 章节对象
  /// [content] 章节内容
  /// [concurrency] 并发数（默认3）
  static Future<void> saveImages(
    BookSource? bookSource,
    Book book,
    BookChapter chapter,
    String content, {
    int? concurrency,
  }) async {
    // 对应原项目: concurrency = AppConfig.threadCount
    final threadCount = concurrency ?? AppConfig.instance.threadCount;
    // 1. 提取所有图片URL
    final imageUrls = extractImageUrls(chapter, content);

    if (imageUrls.isEmpty) {
      return;
    }

    // 2. 分批处理，每批threadCount个（对应原项目 onEachParallel）
    for (var i = 0; i < imageUrls.length; i += threadCount) {
      final batch = imageUrls.skip(i).take(threadCount);
      await Future.wait(
        batch.map((imageUrl) => saveImage(bookSource, book, imageUrl, chapter)),
      );
    }
  }

  /// 保存单张图片（对应原项目 saveImage Line 219-262）
  ///
  /// 原项目并发控制流程：
  /// 1. Check1: isImageExist → return
  /// 2. synchronized: getOrPut Mutex for src
  /// 3. mutex.lock() (阻塞，等待前一个调用者完成)
  /// 4. Check2: isImageExist → return (双重检查)
  /// 5. 下载图片
  /// 6. finally: downloadImages.remove(src) + mutex.unlock()
  ///
  /// 关键对齐点：等待中的调用者在 mutex.lock() 返回后，必须执行 Check2（双重检查）。
  /// 如果首个下载失败，等待的调用者应成为新的 owner 重试下载。
  ///
  /// [bookSource] 书源对象
  /// [book] 书籍对象
  /// [src] 图片URL
  /// [chapter] 章节对象（可选）
  static Future<void> saveImage(
    BookSource? bookSource,
    Book book,
    String src, [
    BookChapter? chapter,
  ]) async {
    // 1. Check1: 检查图片是否已存在（对应原项目 Line 225-227）
    if (await isImageExist(book, src)) {
      return;
    }

    // 对应原项目: val mutex = synchronized(this) { downloadImages.getOrPut(src) { Mutex() } }
    // 使用 while 循环模拟原项目的 mutex.lock() + Check2 行为：
    // - 首次调用: 创建 Completer，成为 owner，执行 Check2 → 下载
    // - 并发调用: 获取已有 Completer，await (阻塞等待)
    //   - 等待结束后执行 Check2 (双重检查)
    //   - 若 Check2 为 true (下载成功): return
    //   - 若 Check2 为 false (下载失败): 循环回去，成为新 owner 重试
    while (true) {
      Completer<void>? myCompleter;
      Future<void>? waitFuture;

      // 2. 获取或创建 Completer（对应原项目 getOrPut Mutex）
      synchronized(() {
        if (_downloadingImages.containsKey(src)) {
          // 已有下载在进行，获取已有的 Completer 用于等待
          waitFuture = _downloadingImages[src]!.future;
        } else {
          // 首次下载（或前一个下载失败后重试），创建新的 Completer 并注册
          myCompleter = Completer<void>();
          _downloadingImages[src] = myCompleter!;
        }
      });

      // 3. 如果已经在下载，等待完成（对应原项目 mutex.lock() 阻塞）
      if (waitFuture != null) {
        await waitFuture;
        // 4. 双重检查（对应原项目 mutex.lock() 后的 Check2 Line 233-235）
        // 关键对齐: 等待结束后必须检查图片是否存在，而不是直接返回
        if (await isImageExist(book, src)) {
          return;
        }
        // 首个下载可能失败，循环回去成为新的 owner 重试下载
        continue;
      }

      // 5. 作为 owner 执行下载
      try {
        // Check2 (双重检查，防止在等待 Completer 创建期间已被下载)
        if (await isImageExist(book, src)) {
          return;
        }

        // 6. 下载图片（对应原项目 AnalyzeUrl.getByteArrayAwait）
        final analyzeUrl = AnalyzeUrl(
          mUrl: src,
          source: bookSource,
          baseUrl: bookSource?.bookSourceUrl ?? '',
        );
        final bytesList = await analyzeUrl.getByteArrayAwait();
        final bytes = Uint8List.fromList(bytesList);

        // 7. 图片解密（对应原项目 runScriptWithContext { ImageUtils.decode() } Line 241-253）
        final decodedBytes = await ImageUtils.decodeAsync(
          src,
          bytes,
          false, // isCover = false，章节图片
          bookSource,
          book: book,
        );

        // 对应原项目 runScriptWithContext { ... }?.let { ... }
        // 当 decodedBytes 为 null（解密失败）时，不写入文件，与原项目对齐
        if (decodedBytes != null) {
          // 8. 验证图片有效性（对应原项目 checkImage Line 246-250）
          // 原项目：即使数据异常也写入文件，避免每次重新下载
          if (!_checkImage(decodedBytes)) {
            AppLog().put(
              '${book.name} ${chapter?.title} 图片 $src 下载错误 数据异常',
            );
          }
          // 9. 写入文件
          await writeImage(book, src, decodedBytes);
        }
      } catch (e) {
        // 对应原项目 Line 254-258: coroutineContext.ensureActive() + AppLog.put
        AppLog().put(
          '${book.name} ${chapter?.title} 图片 $src 下载失败\n$e',
        );
      } finally {
        // 10. 移除下载标记（对应原项目 downloadImages.remove + mutex.unlock）
        synchronized(() {
          _downloadingImages.remove(src);
        });
        myCompleter?.complete();
      }
      return;
    }
  }

  // ==================== 图片文件操作 ====================

  /// 获取图片文件路径（对应原项目 getImage）
  ///
  /// [book] 书籍对象
  /// [src] 图片URL
  ///
  /// 返回: 图片文件对象
  static Future<File> getImage(Book book, String src) async {
    final appDocDir = await getApplicationDocumentsDirectory();

    final imagePath = path.join(
      appDocDir.path,
      'legado',
      cacheFolderName,
      _getBookFolderName(book),
      cacheImageFolderName,
      '${_md5Encode16(src)}.${_getImageSuffix(src)}',
    );

    return File(imagePath);
  }

  /// 删除图片缓存（对应原项目 ReadBookViewModel.refreshImage 中的 vFile.delete()）
  ///
  /// [book] 书籍对象
  /// [src] 图片URL
  static Future<void> deleteImageCache(Book book, String src) async {
    final imageFile = await getImage(book, src);
    if (await imageFile.exists()) {
      await imageFile.delete();
    }
  }

  /// 写入图片文件（对应原项目 writeImage）
  ///
  /// [book] 书籍对象
  /// [src] 图片URL
  /// [bytes] 图片字节数据
  static Future<void> writeImage(Book book, String src, Uint8List bytes) async {
    final imageFile = await getImage(book, src);

    // 创建目录（如果不存在）
    await imageFile.parent.create(recursive: true);

    // 写入文件
    await imageFile.writeAsBytes(bytes, flush: true);
  }

  /// 检查图片是否存在（对应原项目 isImageExist）
  ///
  /// [book] 书籍对象
  /// [src] 图片URL
  ///
  /// 返回: 是否存在
  static Future<bool> isImageExist(Book book, String src) async {
    final imageFile = await getImage(book, src);
    return await imageFile.exists();
  }

  // ==================== 辅助方法 ====================

  /// 检查图片数据是否有效（对应原项目 BookHelp.checkImage Line 387-395）
  ///
  /// 支持 JPEG、PNG、GIF、WebP 文件头检测和 SVG 格式验证
  /// 对应原项目：BitmapFactory.decodeByteArray 检测位图，失败后用 SvgUtils.getSize 验证 SVG
  static bool _checkImage(Uint8List bytes, {String? filePath}) {
    if (bytes.isEmpty) {
      return false;
    }

    // 检查常见的图片文件头（对应原项目 BitmapFactory.decodeByteArray）
    if (bytes.length >= 2) {
      // JPEG: FF D8
      if (bytes[0] == 0xFF && bytes[1] == 0xD8) {
        return true;
      }
      // PNG: 89 50 4E 47
      if (bytes.length >= 4 &&
          bytes[0] == 0x89 &&
          bytes[1] == 0x50 &&
          bytes[2] == 0x4E &&
          bytes[3] == 0x47) {
        return true;
      }
      // GIF: 47 49 46 38
      if (bytes.length >= 4 &&
          bytes[0] == 0x47 &&
          bytes[1] == 0x49 &&
          bytes[2] == 0x46 &&
          bytes[3] == 0x38) {
        return true;
      }
      // WebP: RIFF....WEBP
      if (bytes.length >= 12 &&
          bytes[0] == 0x52 &&
          bytes[1] == 0x49 &&
          bytes[2] == 0x46 &&
          bytes[3] == 0x46 &&
          bytes[8] == 0x57 &&
          bytes[9] == 0x45 &&
          bytes[10] == 0x42 &&
          bytes[11] == 0x50) {
        return true;
      }
    }

    // SVG 验证（对应原项目 SvgUtils.getSize() Line 392）
    // 原项目使用 SvgUtils.getSize(ByteArrayInputStream(bytes)) != null 验证 SVG
    // Flutter 中通过检查 SVG 文件特征来验证
    if (_checkSvg(bytes, filePath: filePath)) {
      return true;
    }

    return false;
  }

  /// 检查字节数据是否为有效的 SVG 格式（对应原项目 SvgUtils.getSize Line 34-46）
  ///
  /// 原项目使用 AndroidSVG 库（SVG.getFromInputStream）解析 SVG 并获取尺寸来判断有效性
  /// Flutter 中通过检查 SVG 文件特征来验证：
  /// - 检查文件内容是否以 `<?xml` 或 `<svg` 开头（去除 BOM 和空白后）
  /// - 或者检查文件扩展名是否为 .svg
  static bool _checkSvg(Uint8List bytes, {String? filePath}) {
    try {
      // 1. 检查文件扩展名是否为 .svg
      if (filePath != null && filePath.toLowerCase().endsWith('.svg')) {
        return true;
      }

      // 2. 检查文件内容特征
      // SVG 文件是文本格式，尝试解码为字符串
      // 过滤掉空字节（处理 UTF-16 编码等情况）
      final content = String.fromCharCodes(bytes.where((b) => b > 0));

      // 去除 BOM 和前导空白
      final trimmed = content.replaceFirst(
        RegExp(r'^(\uFEFF|\uFFFE|\xEF\xBB\xBF|\x00)*\s*'),
        '',
      );

      // 检查是否以 <?xml 或 <svg 开头（对应原项目 SVG 解析成功即有效的逻辑）
      if (trimmed.startsWith('<?xml') || trimmed.startsWith('<svg')) {
        return true;
      }

      // 兜底检查：内容中包含 <svg 标签（处理前面有注释等情况）
      if (content.contains('<svg')) {
        return true;
      }
    } catch (_) {
      // 解码失败，不是有效的 SVG
    }
    return false;
  }

  /// 获取书籍文件夹名称（对应原项目 Book.getFolderName()）
  ///
  /// 直接复用 Book 实体的 getFolderName() 方法，保持正则一致性。
  /// 使用缓存优化，避免重复计算。
  static String _getBookFolderName(Book book) {
    return book.getFolderName();
  }

  /// 获取图片后缀名（对应原项目 BookHelp.getImageSuffix → UrlUtil.getSuffix(src, "jpg")）
  ///
  /// 委托给 [UrlUtils.getSuffix] 正确解析 URL 路径部分获取真实后缀，
  /// 避免使用 contains 误匹配查询参数或路径中的字符串。
  static String _getImageSuffix(String src) {
    return UrlUtils.getSuffix(src, 'jpg');
  }

  /// MD5编码（取中间16位）（对应原项目 MD5Utils.md5Encode16）
  ///
  /// 原项目实现：reStr.substring(8, 24)
  static String _md5Encode16(String input) {
    final bytes = utf8.encode(input);
    final digest = md5.convert(bytes);
    return digest.toString().substring(8, 24);
  }

  // ==================== 章节匹配算法 ====================

  /// 获取当前章节索引（对应原项目 getDurChapter）
  ///
  /// [oldBook] 旧书籍对象
  /// [newChapterList] 新章节列表
  ///
  /// 返回: 当前章节索引
  static int getDurChapter(Book oldBook, List<BookChapter> newChapterList) {
    return getDurChapterByParams(
      oldBook.durChapterIndex,
      oldBook.durChapterTitle,
      newChapterList,
      oldBook.totalChapterNum,
    );
  }

  /// 根据参数获取当前章节索引（对应原项目 getDurChapter重载）
  ///
  /// [oldDurChapterIndex] 旧章节索引
  /// [oldDurChapterName] 旧章节名称
  /// [newChapterList] 新章节列表
  /// [oldChapterListSize] 旧章节列表大小
  ///
  /// 返回: 当前章节索引
  static int getDurChapterByParams(
    int oldDurChapterIndex,
    String? oldDurChapterName,
    List<BookChapter> newChapterList,
    int oldChapterListSize,
  ) {
    if (oldDurChapterIndex <= 0) return 0;
    if (newChapterList.isEmpty) return oldDurChapterIndex;

    final oldChapterNum = _getChapterNum(oldDurChapterName);
    final oldName = _getPureChapterName(oldDurChapterName);
    final newChapterSize = newChapterList.length;

    final durIndex = oldChapterListSize == 0
        ? oldDurChapterIndex
        : oldDurChapterIndex * oldChapterListSize ~/ newChapterSize;

    final min = _max(0, _min(oldDurChapterIndex, durIndex) - 10);
    final max = _min(
      newChapterSize - 1,
      _max(oldDurChapterIndex, durIndex) + 10,
    );

    var nameSim = 0.0;
    var newIndex = 0;
    var newNum = 0;

    // 1. 使用Jaccard相似度匹配章节名
    if (oldName.isNotEmpty) {
      for (var i = min; i <= max; i++) {
        final newName = _getPureChapterName(newChapterList[i].title);
        final temp = _jaccardSimilarity(oldName, newName);
        if (temp > nameSim) {
          nameSim = temp;
          newIndex = i;
        }
      }
    }

    // 2. 如果相似度不够，使用章节号匹配
    if (nameSim < 0.96 && oldChapterNum > 0) {
      for (var i = min; i <= max; i++) {
        final temp = _getChapterNum(newChapterList[i].title);
        if (temp == oldChapterNum) {
          newNum = temp;
          newIndex = i;
          break;
        } else if ((temp - oldChapterNum).abs() <
            (newNum - oldChapterNum).abs()) {
          newNum = temp;
          newIndex = i;
        }
      }
    }

    // 3. 返回结果
    return (nameSim > 0.96 || (newNum - oldChapterNum).abs() < 1)
        ? newIndex
        : _min(_max(0, newChapterList.length - 1), oldDurChapterIndex);
  }

  /// Jaccard相似度计算（对应原项目 JaccardSimilarity）
  ///
  /// [s1] 字符串1
  /// [s2] 字符串2
  ///
  /// 返回: 相似度 (0.0-1.0)
  static double _jaccardSimilarity(String s1, String s2) {
    if (s1.isEmpty && s2.isEmpty) return 1.0;
    if (s1.isEmpty || s2.isEmpty) return 0.0;

    // 将字符串转换为字符集合
    final set1 = s1.runes.toSet();
    final set2 = s2.runes.toSet();

    // 计算交集和并集
    final intersection = set1.intersection(set2).length;
    final union = set1.union(set2).length;

    // 对应原项目 Apache Commons JaccardSimilarity: Math.round(result * 100.0) / 100.0
    // 四舍五入到 2 位小数
    if (union == 0) return 0.0;
    final result = intersection / union;
    return (result * 100).round() / 100;
  }

  /// 提取章节号（对应原项目 getChapterNum）
  ///
  /// [chapterName] 章节名称
  ///
  /// 返回: 章节号，失败返回-1
  static int _getChapterNum(String? chapterName) {
    if (chapterName == null) return -1;

    // 全角转半角并去除空白（对应原项目: replace(regexA, "")）
    final chapterName1 = StringUtils.fullToHalf(
      chapterName,
    ).replaceAll(_regexA, '');

    // 尝试匹配模式1: 第X章/节/篇/回/集/话
    final match1 = _chapterNamePattern1.firstMatch(chapterName1);

    // 尝试匹配模式2: 数字+标点
    final match2 = _chapterNamePattern2.firstMatch(chapterName1);

    final matched = match1?.group(1) ?? match2?.group(1) ?? '-1';
    return StringUtils.stringToInt(matched);
  }

  /// 提取纯章节名（对应原项目 getPureChapterName）
  ///
  /// [chapterName] 章节名称
  ///
  /// 返回: 纯章节名（去除序号和括号）
  static String _getPureChapterName(String? chapterName) {
    if (chapterName == null) return '';

    // 对应原项目: StringUtils.fullToHalf(chapterName)
    //   .replace(regexA, "").replace(regexB, "").replace(regexC, "").replace(regexOther, "")
    var result = StringUtils.fullToHalf(chapterName);

    // 1. 去除空白（对应原项目: replace(regexA, "")）
    result = result.replaceAll(_regexA, '');

    // 2. 去除章节序号（对应原项目: replace(regexB, "")）
    result = result.replaceAll(_regexB, '');

    // 3. 去除括号内容（对应原项目: replace(regexC, "")）
    result = result.replaceAll(_regexC, '');

    // 4. 去除非字母数字和中日韩文字（对应原项目: replace(regexOther, "")）
    result = result.replaceAll(_regexOther, '');

    return result;
  }

  /// 最大值（辅助方法）
  static int _max(int a, int b) => a > b ? a : b;

  /// 最小值（辅助方法）
  static int _min(int a, int b) => a < b ? a : b;

  // ==================== EPUB/PDF支持 ====================

  /// 获取EPUB文件（对应原项目 getEpubFile）
  ///
  /// [book] 书籍对象
  ///
  /// 返回: ZIP文件对象（用于读取EPUB内容）
  ///
  /// 对应原项目 BookHelp.kt Line 287-306:
  ///   private fun getEpubFile(book: Book): Archive? {
  ///       val cacheFile = downloadDir.getFile(cacheEpubFolderName, book.originName)
  ///           ?: throw NoStackTraceException("epub文件不存在")
  ///       return ZipUtils.getArchive(cacheFile)
  ///   }
  ///
  /// **关键**: epub 缓存目录与 book_cache **同级**（对应原项目 `downloadDir.getFile(cacheEpubFolderName, ...)`），
  /// 不应嵌套在 book_cache 内部。
  static Future<Archive?> getEpubFile(Book book) async {
    if (!book.isEpub) {
      return null;
    }

    final appDocDir = await getApplicationDocumentsDirectory();
    // 对应原项目: downloadDir.getFile(cacheEpubFolderName) - 与 book_cache 同级
    final epubCacheDir = Directory(
      path.join(appDocDir.path, 'legado', cacheEpubFolderName),
    );

    // 创建缓存目录
    if (!await epubCacheDir.exists()) {
      await epubCacheDir.create(recursive: true);
    }

    // 对应原项目: downloadDir.getFile(cacheEpubFolderName, book.originName)
    final cacheFile = File(path.join(epubCacheDir.path, book.originName));
    if (!await cacheFile.exists()) {
      // 缓存不存在则从原始路径读取
      final epubFile = File(book.bookUrl);
      if (!await epubFile.exists()) {
        throw FileSystemException('EPUB文件不存在', book.bookUrl);
      }
      // 复制到缓存目录（对应原项目缓存机制）
      await epubFile.copy(cacheFile.path);
    }

    // 读取ZIP文件
    final bytes = await cacheFile.readAsBytes();
    return ZipDecoder().decodeBytes(bytes);
  }

  /// 获取书籍文件路径（对应原项目 getBookPFD）
  ///
  /// [book] 书籍对象
  ///
  /// 返回: 文件路径字符串
  ///
  /// 注意: Android的ParcelFileDescriptor在Flutter中不需要，直接返回文件路径
  ///
  /// 对齐原项目 @Throws(IOException):异常向上传播,由调用方处理。
  static Future<String?> getBookFilePath(Book book) async {
    if (!book.isLocal) {
      return null;
    }

    final file = File(book.bookUrl);

    // 检查文件是否存在
    if (await file.exists()) {
      return file.path;
    }

    return null;
  }

  /// 同步执行（模拟Kotlin的synchronized）
  static T synchronized<T>(T Function() block) {
    // Dart是单线程的，不需要真正的synchronized
    // 这里只是为了代码对齐
    return block();
  }

  // ==================== 书籍格式化 ====================

  /// 格式化书名（对应原项目 formatBookName Line 477-481）
  ///
  /// 使用 AppPattern.nameRegex 正则（对应原项目 AppPattern.nameRegex）：
  /// `\s+作\s*者.*|\s+\S+\s+著`
  ///
  /// [name] 原始书名
  ///
  /// 返回: 格式化后的书名
  static String formatBookName(String name) {
    return name.replaceAll(AppPattern.nameRegex, '').trim();
  }

  /// 格式化作者（对应原项目 formatBookAuthor Line 486-490）
  ///
  /// 使用 AppPattern.authorRegex 正则（对应原项目 AppPattern.authorRegex）：
  /// `^\s*作\s*者[:：\s]+|\s+著`
  ///
  /// [author] 原始作者名
  ///
  /// 返回: 格式化后的作者名
  static String formatBookAuthor(String author) {
    return author.replaceAll(AppPattern.authorRegex, '').trim();
  }

  /// 清除无效缓存（对应原项目 BookHelp.clearInvalidCache() Line 96-123）
  ///
  /// **功能**：
  /// 1. 遍历所有书籍，清除漫画缓存
  /// 2. 删除无效的书籍缓存文件夹
  /// 3. 删除无效的 EPUB 缓存文件
  /// 4. 删除临时文件和共享文件
  ///
  /// 对齐原项目 withContext(IO) 的批量清理逻辑,记录日志而非吞掉异常。
  static Future<void> clearInvalidCache() async {
    try {
      final appDocDir = await getApplicationDocumentsDirectory();
      final legadoDir = Directory(path.join(appDocDir.path, 'legado'));

      if (!await legadoDir.exists()) {
        return;
      }

      // 1. 获取所有书籍，收集有效的文件夹名称和 EPUB 文件名
      final books = await appDb.bookDao.all;
      final bookFolderNames = <String>{};
      final epubOriginNames = <String>{};

      for (final book in books) {
        // 清除漫画缓存（对应原项目 Line 100）
        await _clearComicCache(book);

        // 收集书籍文件夹名称（对应原项目 Line 101）
        bookFolderNames.add(book.getFolderName());

        // 如果是 EPUB，收集原始文件名（对应原项目 Line 102-103）
        if (book.isEpub) {
          epubOriginNames.add(book.originName);
        }
      }

      // 2. 删除无效的书籍缓存文件夹（对应原项目 Line 104-108）
      // 原项目不检查文件类型，直接删除名称不在 bookFolderNames 中的条目
      final cacheDir = Directory(path.join(legadoDir.path, cacheFolderName));

      if (await cacheDir.exists()) {
        final bookFiles = await cacheDir.list().toList();
        for (final bookFile in bookFiles) {
          final name = bookFile.uri.pathSegments.last;
          if (!bookFolderNames.contains(name)) {
            await bookFile.delete(recursive: true);
          }
        }
      }

      // 3. 删除无效的 EPUB 缓存文件（对应原项目 Line 109-113）
      //
      // 对应原项目 BookHelp.kt Line 109-113:
      //   downloadDir.getFile(cacheEpubFolderName)?.let { ... }
      //
      // **关键**: epub 目录与 book_cache 同级，路径为 `<legado>/epub`
      final epubCacheDir = Directory(
        path.join(legadoDir.path, cacheEpubFolderName),
      );

      if (await epubCacheDir.exists()) {
        final epubFiles = await epubCacheDir.list().toList();
        for (final epubFile in epubFiles) {
          final name = epubFile.uri.pathSegments.last;
          if (!epubOriginNames.contains(name)) {
            await epubFile.delete(recursive: true);
          }
        }
      }

      // 4. 删除临时文件（对应原项目 Line 114）
      // ArchiveUtils.TEMP_PATH 在 Flutter 中不需要，因为 archive 包不创建临时文件

      // 5. 删除共享文件（对应原项目 Line 115-118）
      final filesDir = appDocDir;
      await _deleteIfExists(
        File(path.join(filesDir.path, 'shareBookSource.json')),
      );
      await _deleteIfExists(
        File(path.join(filesDir.path, 'shareRssSource.json')),
      );
      await _deleteIfExists(File(path.join(filesDir.path, 'books.json')));
    } catch (e) {
      AppLog().put('清除无效缓存失败', error: e);
    }
  }

  /// 清除漫画缓存（对应原项目 clearComicCache Line 126-158）
  ///
  /// 私有方法（对应原项目 `private fun clearComicCache`）。
  ///
  /// 基于imageRetainNum/preDownloadNum的选择性清理：
  /// - 只处理漫画（isImage）书籍
  /// - imageRetainNum为0时不清除已缓存数据
  /// - 向前保留imageRetainNum章，向后保留preDownloadNum章
  /// - 保留范围内的图片，删除范围外的图片
  ///
  /// 对齐原项目:批量清理中的单项操作,记录日志而非吞掉异常,避免一本失败影响整体。
  static Future<void> _clearComicCache(Book book) async {
    try {
      // 只处理漫画，imageRetainNum为0时不清除已缓存数据
      if (!book.isImage || AppConfig().imageRetainNum == 0) {
        return;
      }

      // 向前保留设定数量，向后保留预下载数量
      final startIndex = book.durChapterIndex - AppConfig().imageRetainNum;
      final endIndex = book.durChapterIndex + AppConfig().preDownloadNum;

      // 获取需要保留章节的图片信息
      // 对应原项目: appDb.bookChapterDao.getChapterList(book.bookUrl, startIndex, endIndex)
      // 注意: 原项目不裁剪负数 startIndex，DAO 层的 WHERE index >= startIndex 会自动处理
      final chapterList = await appDb.bookChapterDao.getChapterListWithRange(
        book.bookUrl,
        startIndex,
        endIndex,
      );

      final imgNames = <String>{};
      for (final chapter in chapterList) {
        final content = await getContent(book, chapter);
        if (content != null) {
          for (final match in AppPattern.imgPattern.allMatches(content)) {
            final src = match.group(1);
            if (src != null) {
              final mSrc = NetworkUtils.getAbsoluteURL(chapter.url, src);
              imgNames.add('${_md5Encode16(mSrc)}.${_getImageSuffix(mSrc)}');
            }
          }
        }
      }

      // 删除不在保留范围内的图片
      final appDocDir = await getApplicationDocumentsDirectory();
      final imageDir = Directory(
        path.join(
          appDocDir.path,
          'legado',
          cacheFolderName,
          _getBookFolderName(book),
          cacheImageFolderName,
        ),
      );

      if (await imageDir.exists()) {
        final files = await imageDir.list().toList();
        for (final file in files) {
          if (file is File && !imgNames.contains(file.uri.pathSegments.last)) {
            await file.delete();
          }
        }
      }
    } catch (e) {
      AppLog().put('清除漫画缓存失败 ${book.name}', error: e);
    }
  }

  /// 辅助方法：如果文件存在则删除
  static Future<void> _deleteIfExists(File file) async {
    if (await file.exists()) {
      await file.delete();
    }
  }

  // ==================== 章节内容管理（对应原项目 Line 426-433）====================

  /// 删除章节内容缓存（对应原项目 BookHelp.delContent Line 426-433）
  ///
  /// **参数**：
  /// - `book`: 书籍实体
  /// - `bookChapter`: 章节实体
  ///
  /// **功能**：
  /// 删除指定章节的缓存文件
  ///
  /// 对齐原项目:无 try-catch,通过 createFileIfNotExist().delete() 直接操作。
  static Future<void> delContent(Book book, BookChapter bookChapter) async {
    // 1. 获取应用文档目录（与其他方法保持一致）
    final appDocDir = await getApplicationDocumentsDirectory();

    // 2. 构建缓存文件路径（对应原项目 Line 427-432）
    final cachePath = path.join(
      appDocDir.path,
      'legado',
      cacheFolderName,
      _getBookFolderName(book),
      bookChapter.getFileName(),
    );

    // 3. 删除文件
    final cacheFile = File(cachePath);
    await _deleteIfExists(cacheFile);
  }

  /// 设置是否禁用正文的去除重复标题（对应原项目 setRemoveSameTitle Line 438-459）
  ///
  /// [book] 书籍对象
  /// [bookChapter] 章节对象
  /// [removeSameTitleFlag] 是否去除重复标题
  ///
  /// 对齐原项目:无 try-catch,通过 createFileIfNotExist/delete 直接操作文件。
  static Future<void> setRemoveSameTitle(
    Book book,
    BookChapter bookChapter,
    bool removeSameTitleFlag,
  ) async {
    final fileName = bookChapter.getFileName(suffix: 'nr');
    final appDocDir = await getApplicationDocumentsDirectory();
    final nrFilePath = path.join(
      appDocDir.path,
      'legado',
      cacheFolderName,
      _getBookFolderName(book),
      fileName,
    );

    // 对应原项目: 获取 ContentProcessor 实例并操作内存缓存
    final contentProcessor = await ContentProcessor.getAsync(book);

    if (removeSameTitleFlag) {
      // 启用去除重复标题：删除标记文件并清除内存缓存
      contentProcessor.removeSameTitleCache.remove(fileName);
      final nrFile = File(nrFilePath);
      if (await nrFile.exists()) {
        await nrFile.delete();
      }
    } else {
      // 禁用去除重复标题：创建标记文件并添加到内存缓存
      contentProcessor.removeSameTitleCache.add(fileName);
      final nrFile = File(nrFilePath);
      if (!await nrFile.exists()) {
        await nrFile.parent.create(recursive: true);
        await nrFile.writeAsString('');
      }
    }
  }

  /// 获取是否去除重复标题（对应原项目 removeSameTitle Line 464-472）
  ///
  /// [book] 书籍对象
  /// [bookChapter] 章节对象
  ///
  /// 返回: 是否去除重复标题（标记文件不存在时返回true）
  ///
  /// 对齐原项目:无 try-catch,通过 File(path).exists() 检查。
  static Future<bool> removeSameTitle(Book book, BookChapter bookChapter) async {
    final appDocDir = await getApplicationDocumentsDirectory();
    final nrFilePath = path.join(
      appDocDir.path,
      'legado',
      cacheFolderName,
      _getBookFolderName(book),
      bookChapter.getFileName(suffix: 'nr'),
    );
    // 标记文件不存在时，表示需要去除重复标题
    return !await File(nrFilePath).exists();
  }
}

/// 章节正文缓存版本令牌（对应上游 ContentSaveToken）
class ContentSaveToken {
  const ContentSaveToken(this.bookUrl, this.chapterIndex, this.version);

  /// 书源内的书号
  final String bookUrl;

  /// 章节序号（上层以 index 认章）
  final int chapterIndex;

  /// 取令牌时的版本号
  final int version;
}

