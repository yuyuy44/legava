/// 书籍帮助类 - 对应原 Android 项目的 help/book/BookHelp.kt
///
/// 负责书籍内容的保存、图片下载等功能
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data'; // Uint8List
import 'package:legado_flutter/data/app_database.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:crypto/crypto.dart';
import 'package:archive/archive_io.dart'; // ZIP解压支持
import 'dart:convert';
import '../../data/entities/book.dart';
import '../../data/entities/book_chapter.dart';
import '../../data/entities/book_source.dart';
import '../../models/analyze_rule/analyze_url.dart';
import '../../utils/network_utils.dart';
import '../../utils/image_utils.dart'; // ImageUtils
import '../../utils/string_utils.dart'; // StringUtils
// ArchiveUtils
import '../../constants/event_bus.dart'; // EventBus, postEvent
import '../../helpers/config/app_config.dart'; // AppConfig
import '../../models/local_book/local_book.dart'; // LocalBookUtils
import 'book_extensions.dart'; // Book扩展方法（isLocalTxt等）

/// 书籍帮助类
class BookHelp {
  // ==================== 单例模式 ====================
  static final BookHelp _instance = BookHelp._internal();
  factory BookHelp() => _instance;
  BookHelp._internal();

  // ==================== 常量定义（对应原项目 companion object）====================

  /// 缓存文件夹名称
  static const String cacheFolderName = 'book_cache';

  /// 图片缓存文件夹名称
  static const String cacheImageFolderName = 'images';

  /// 文本缓存文件夹名称
  static const String cacheTextFolderName = 'text';

  // ==================== 并发控制 ====================

  /// 正在下载的图片Map（防止重复下载）
  static final Map<String, Completer<void>> _downloadingImages = {};

  // ==================== 缓存清理 ====================

  /// 清除所有缓存（对应原项目 BookHelp.clearCache Line 65-69）
  static Future<void> clearCache() async {
    try {
      final appDocDir = await getApplicationDocumentsDirectory();
      final cacheDir = Directory(
        path.join(appDocDir.path, 'legado', cacheFolderName),
      );

      if (await cacheDir.exists()) {
        await cacheDir.delete(recursive: true);
        print('BookHelp.clearCache - 缓存已清除');
      } else {
        print('BookHelp.clearCache - 缓存目录不存在');
      }
    } catch (e) {
      print('BookHelp.clearCache - 清除缓存失败: $e');
    }
  }

  /// 清除指定书籍的缓存（对应原项目 BookHelp.clearCache(book) Line 71-74）
  static Future<void> clearBookCache(Book book) async {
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
        print('BookHelp.clearBookCache - 书籍缓存已清除: ${book.name}');
      } else {
        print('BookHelp.clearBookCache - 书籍缓存目录不存在: ${book.name}');
      }
    } catch (e) {
      print('BookHelp.clearBookCache - 清除书籍缓存失败: $e');
    }
  }

  // ==================== 内容保存 ====================

  /// 保存章节内容（对应原项目 saveContent）
  ///
  /// [bookSource] 书源对象
  /// [book] 书籍对象
  /// [bookChapter] 章节对象
  /// [content] 章节内容
  static Future<void> saveContent(
    BookSource bookSource,
    Book book,
    BookChapter bookChapter,
    String content,
  ) async {
    try {
      // 1. 保存文本
      await saveText(book, bookChapter, content);

      // 2. 发送事件总线通知（对应原项目 Line 169: postEvent(EventBus.SAVE_CONTENT, Pair(book, bookChapter))）
      postEvent(EventBus.saveContent, {'book': book, 'chapter': bookChapter});

      print('章节内容已保存: ${book.name} - ${bookChapter.title}');
    } catch (e) {
      print('保存正文失败: ${book.name} ${bookChapter.title} - $e');
    }
  }

  /// 保存文本内容（对应原项目 saveText）
  ///
  /// [book] 书籍对象
  /// [bookChapter] 章节对象
  /// [content] 章节内容
  static Future<void> saveText(
    Book book,
    BookChapter bookChapter,
    String content,
  ) async {
    if (content.isEmpty) return;

    try {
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

      print('文本已保存: ${bookChapter.title}');
    } catch (e) {
      print('保存文本失败: $e');
    }
  }

  // ==================== 缓存管理 ====================

  /// 清除指定书籍的缓存（对应原项目 clearCache(book: Book)）
  ///
  /// [book] 书籍对象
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
        print('${book.name} 缓存已清除');
      }
    } catch (e) {
      print('清除${book.name}缓存失败: $e');
    }
  }

  /// 更新缓存文件夹名称（对应原项目 updateCacheFolder）
  ///
  /// 当书籍改名时，需要移动缓存文件夹
  ///
  /// [oldBook] 旧书籍对象
  /// [newBook] 新书籍对象
  static Future<void> updateCacheFolder(Book oldBook, Book newBook) async {
    try {
      final oldFolderName = _getBookFolderName(oldBook);
      final newFolderName = _getBookFolderName(newBook);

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
        print('缓存文件夹已更新: $oldFolderName -> $newFolderName');
      }
    } catch (e) {
      print('更新缓存文件夹失败: $e');
    }
  }

  /// 获取章节文件列表（对应原项目 getChapterFiles）
  ///
  /// [book] 书籍对象
  ///
  /// 返回: 章节文件名集合
  static Future<Set<String>> getChapterFiles(Book book) async {
    final fileNames = <String>{};

    // TXT本地书不需要缓存
    if (book.isLocalTxt) {
      return fileNames;
    }

    try {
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
        final files = await chapterDir.list().toList();
        for (final file in files) {
          if (file is File) {
            fileNames.add(file.uri.pathSegments.last);
          }
        }
      }
    } catch (e) {
      print('获取章节文件列表失败: $e');
    }

    return fileNames;
  }

  /// 检测章节是否已下载（对应原项目 hasContent）
  ///
  /// [book] 书籍对象
  /// [bookChapter] 章节对象
  ///
  /// 返回: 是否已下载
  static Future<bool> hasContent(Book book, BookChapter bookChapter) async {
    // TXT本地书或卷标题直接返回true
    if (book.isLocalTxt ||
        (bookChapter.isVolume &&
            bookChapter.url.startsWith(bookChapter.title))) {
      return true;
    }

    try {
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
    } catch (e) {
      print('检测章节内容失败: $e');
      return false;
    }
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
      final imgPattern = RegExp(
        r'<img[^>]*src\s*=\s*["\x27]?([^"\x27>\s]+)["\x27]?[^>]*>',
        caseSensitive: false,
      );
      for (final match in imgPattern.allMatches(content)) {
        final src = match.group(1);
        if (src != null) {
          final imageFile = await getImage(book, src);
          if (!await imageFile.exists()) {
            ret = false;
            continue;
          }
          // 检查图片文件是否有效（非空且为合法图片格式）
          final bytes = await imageFile.readAsBytes();
          if (!_checkImage(Uint8List.fromList(bytes))) {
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
  static Future<String?> getContent(Book book, BookChapter bookChapter) async {
    try {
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
    } catch (e) {
      print('读取章节内容失败: ${book.name} - ${bookChapter.title} - $e');
      return null;
    }
  }

  /// 清理无效图片（对应原项目 clearInvalidImages）
  ///
  /// [book] 书籍对象
  /// [imageNames] 有效图片文件名集合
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
            print('删除无效图片: ${file.uri.pathSegments.last}');
          }
        }
      }
    } catch (e) {
      print('清理无效图片失败: $e');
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

    // 正则表达式提取img标签的src属性（对应原项目 AppPattern.imgPattern）
    final imgPattern = RegExp(
      r'<img[^>]*src\s*=\s*["\x27]?([^"\x27>\s]+)["\x27]?[^>]*>',
      caseSensitive: false,
    );

    for (final match in imgPattern.allMatches(content)) {
      final src = match.group(1);
      if (src != null && src.isNotEmpty) {
        // 转换为绝对URL（对应原项目 NetworkUtils.getAbsoluteURL）
        final absoluteUrl = NetworkUtils.getAbsoluteURL(chapter.url, src);
        imageUrls.add(absoluteUrl);
      }
    }

    return imageUrls;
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
    BookSource bookSource,
    Book book,
    BookChapter chapter,
    String content, {
    int concurrency = 3,
  }) async {
    // 1. 提取所有图片URL
    final imageUrls = extractImageUrls(chapter, content);

    if (imageUrls.isEmpty) {
      return;
    }

    print('开始下载图片，共${imageUrls.length}张，并发数: $concurrency');

    // 2. 分批处理，每批concurrency个（对应原项目 onEachParallel）
    for (var i = 0; i < imageUrls.length; i += concurrency) {
      final batch = imageUrls.skip(i).take(concurrency);
      await Future.wait(
        batch.map((imageUrl) => saveImage(bookSource, book, imageUrl, chapter)),
      );
    }

    print('图片下载完成');
  }

  /// 保存单张图片（对应原项目 saveImage）
  ///
  /// [bookSource] 书源对象
  /// [book] 书籍对象
  /// [src] 图片URL
  /// [chapter] 章节对象（可选）
  static Future<void> saveImage(
    BookSource bookSource,
    Book book,
    String src, [
    BookChapter? chapter,
  ]) async {
    // 1. 检查图片是否已存在
    if (await isImageExist(book, src)) {
      return;
    }

    // 2. 防止重复下载（对应原项目 downloadImages Mutex）
    Completer<void>? completer;
    synchronized(() {
      if (_downloadingImages.containsKey(src)) {
        completer = _downloadingImages[src];
      } else {
        completer = Completer<void>();
        _downloadingImages[src] = completer!;
      }
    });

    // 如果已经在下载，等待完成
    if (completer != null && _downloadingImages[src] != completer) {
      await completer!.future;
      return;
    }

    try {
      // 3. 双重检查（防止在等待期间已被下载）
      if (await isImageExist(book, src)) {
        return;
      }

      // 4. 下载图片（对应原项目 AnalyzeUrl.getByteArrayAwait）
      final analyzeUrl = AnalyzeUrl(mUrl: src, source: bookSource);
      final bytesList = await analyzeUrl.getByteArrayAwait();
      var bytes = Uint8List.fromList(bytesList);

      // 5. 图片解密（如果需要）- 对应原项目 ImageUtils.decode
      final decodedBytes = await ImageUtils.decodeAsync(
        src,
        bytes,
        false, // isCover = false，章节图片
        bookSource,
        book: book,
      );

      if (decodedBytes != null) {
        bytes = decodedBytes;
      }

      // 6. 验证图片有效性
      if (!_checkImage(bytes)) {
        print('${book.name} ${chapter?.title} 图片 $src 下载错误: 数据异常');
        // 即使数据异常也要写入文件，避免每次都重新下载
      }

      // 7. 写入文件
      await writeImage(book, src, bytes);

      print('${book.name} ${chapter?.title} 图片下载成功: $src');
    } catch (e) {
      print('${book.name} ${chapter?.title} 图片 $src 下载失败: $e');
    } finally {
      // 8. 移除下载标记
      synchronized(() {
        _downloadingImages.remove(src);
      });
      completer?.complete();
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

  /// 检查图片数据是否有效
  static bool _checkImage(Uint8List bytes) {
    if (bytes.isEmpty) {
      return false;
    }

    // 检查常见的图片文件头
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

    return false;
  }

  /// 获取书籍文件夹名称（对应原项目 Book.getFolderName()）
  ///
  /// 格式：书名前9位 + MD5(bookUrl)16位
  static String _getBookFolderName(Book book) {
    String name = book.name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '');
    if (name.length > 9) name = name.substring(0, 9);
    return '$name${_md5Encode16(book.bookUrl)}';
  }

  /// 获取图片后缀名
  static String _getImageSuffix(String src) {
    // 从URL中提取后缀
    final lowerSrc = src.toLowerCase();

    if (lowerSrc.contains('.jpg') || lowerSrc.contains('.jpeg')) {
      return 'jpg';
    } else if (lowerSrc.contains('.png')) {
      return 'png';
    } else if (lowerSrc.contains('.gif')) {
      return 'gif';
    } else if (lowerSrc.contains('.webp')) {
      return 'webp';
    } else if (lowerSrc.contains('.bmp')) {
      return 'bmp';
    }

    // 默认返回jpg
    return 'jpg';
  }

  /// MD5编码（取前16位）（对应原项目 MD5Utils.md5Encode16）
  static String _md5Encode16(String input) {
    final bytes = utf8.encode(input);
    final digest = md5.convert(bytes);
    return digest.toString().substring(0, 16);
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

    return union == 0 ? 0.0 : intersection / union;
  }

  /// 提取章节号（对应原项目 getChapterNum）
  ///
  /// [chapterName] 章节名称
  ///
  /// 返回: 章节号，失败返回-1
  static int _getChapterNum(String? chapterName) {
    if (chapterName == null) return -1;

    // 全角转半角并去除空白
    final chapterName1 = StringUtils.fullToHalf(
      chapterName,
    ).replaceAll(RegExp(r'\s'), '');

    // 尝试匹配模式1: 第X章/节/篇/回/集/话
    final pattern1 = RegExp(r'.*?第([\d零〇一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]+)[章节篇回集话]');
    final match1 = pattern1.firstMatch(chapterName1);

    // 尝试匹配模式2: 数字+标点
    final pattern2 = RegExp(
      r'^(?:[\d零〇一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]+[,:、])*([\d零〇一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]+)(?:[,:、]|\.[^\d])',
    );
    final match2 = pattern2.firstMatch(chapterName1);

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

    var result = StringUtils.fullToHalf(chapterName);

    // 1. 去除空白
    result = result.replaceAll(RegExp(r'\s'), '');

    // 2. 去除章节序号
    final regexB = RegExp(
      r'^.*?第(?:[\d零〇一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]+)[章节篇回集话](?!$)|^(?:[\d零〇一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]+[,:、])*(?:[\d零〇一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]+)(?:[,:、](?!$)|\.(?=[^\d]))',
    );
    result = result.replaceAll(regexB, '');

    // 3. 去除括号内容
    final regexC = RegExp(
      r'(?!^)(?:[〖【《〔\[{(][^〖【《〔\[{()〕》】〗\]}]+)?[)〕》】〗\]}]$|^[〖【《〔\[{(](?:[^〖【《〔\[{()〕》】〗\]}]+[〕》】〗\]})])?(?!$)',
    );
    result = result.replaceAll(regexC, '');

    // 4. 去除非字母数字和中日韩文字
    final regexOther = RegExp(
      r'[^\w\u4E00-\u9FEF〇\u3400-\u4DBF\u20000-\u2A6DF\u2A700-\u2EBEF]',
    );
    result = result.replaceAll(regexOther, '');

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
  static Future<Archive?> getEpubFile(Book book) async {
    try {
      if (!book.isEpub) {
        print('不是EPUB文件');
        return null;
      }

      final appDocDir = await getApplicationDocumentsDirectory();
      final epubCacheDir = Directory(
        path.join(appDocDir.path, 'legado', cacheFolderName, 'epub'),
      );

      // 创建缓存目录
      if (!await epubCacheDir.exists()) {
        await epubCacheDir.create(recursive: true);
      }

      final epubFile = File(book.bookUrl);

      // 检查文件是否存在
      if (!await epubFile.exists()) {
        throw FileSystemException('EPUB文件不存在', book.bookUrl);
      }

      // 读取ZIP文件
      final bytes = await epubFile.readAsBytes();
      final archive = ZipDecoder().decodeBytes(bytes);

      print('EPUB文件已加载: ${book.name}');
      return archive;
    } catch (e) {
      print('获取EPUB文件失败: $e');
      return null;
    }
  }

  /// 获取书籍文件路径（对应原项目 getBookPFD）
  ///
  /// [book] 书籍对象
  ///
  /// 返回: 文件路径字符串
  ///
  /// 注意: Android的ParcelFileDescriptor在Flutter中不需要，直接返回文件路径
  static Future<String?> getBookFilePath(Book book) async {
    try {
      if (!book.isLocal) {
        print('不是本地书籍');
        return null;
      }

      final file = File(book.bookUrl);

      // 检查文件是否存在
      if (await file.exists()) {
        print('书籍文件路径: ${file.path}');
        return file.path;
      }

      print('书籍文件不存在: ${book.bookUrl}');
      return null;
    } catch (e) {
      print('获取书籍文件路径失败: $e');
      return null;
    }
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
  /// 使用原项目 AppPattern.nameRegex 正则：`\s+作\s*者.*|\s+\S+\s+著`
  ///
  /// [name] 原始书名
  ///
  /// 返回: 格式化后的书名
  static String formatBookName(String name) {
    // 对应原项目 AppPattern.nameRegex: \s+作\s*者.*|\s+\S+\s+著
    final nameRegex = RegExp(r'\s+作\s*者.*|\s+\S+\s+著');
    return name.replaceAll(nameRegex, '').trim();
  }

  /// 格式化作者（对应原项目 formatBookAuthor Line 486-490）
  ///
  /// 使用原项目 AppPattern.authorRegex 正则：`^\s*作\s*者[:：\s]+|\s+著`
  ///
  /// [author] 原始作者名
  ///
  /// 返回: 格式化后的作者名
  static String formatBookAuthor(String author) {
    // 对应原项目 AppPattern.authorRegex: ^\s*作\s*者[:：\s]+|\s+著
    final authorRegex = RegExp(r'^\s*作\s*者[:：\s]+|\s+著');
    return author.replaceAll(authorRegex, '').trim();
  }

  /// 清除无效缓存（对应原项目 BookHelp.clearInvalidCache() Line 96-123）
  ///
  /// **功能**：
  /// 1. 遍历所有书籍，清除漫画缓存
  /// 2. 删除无效的书籍缓存文件夹
  /// 3. 删除无效的 EPUB 缓存文件
  /// 4. 删除临时文件和共享文件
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
        await clearComicCache(book);

        // 收集书籍文件夹名称（对应原项目 Line 101）
        bookFolderNames.add(book.getFolderName());

        // 如果是 EPUB，收集原始文件名（对应原项目 Line 102-103）
        if (book.isEpub) {
          epubOriginNames.add(book.originName);
        }
      }

      // 2. 删除无效的书籍缓存文件夹（对应原项目 Line 104-108）
      final cacheDir = Directory(path.join(legadoDir.path, cacheFolderName));

      if (await cacheDir.exists()) {
        final bookFiles = await cacheDir.list().toList();
        for (final bookFile in bookFiles) {
          if (bookFile is Directory &&
              !bookFolderNames.contains(bookFile.uri.pathSegments.last)) {
            await bookFile.delete(recursive: true);
            print('删除无效书籍缓存: ${bookFile.uri.pathSegments.last}');
          }
        }
      }

      // 3. 删除无效的 EPUB 缓存文件（对应原项目 Line 109-113）
      const cacheEpubFolderName = 'epub';
      final epubCacheDir = Directory(
        path.join(legadoDir.path, cacheFolderName, cacheEpubFolderName),
      );

      if (await epubCacheDir.exists()) {
        final epubFiles = await epubCacheDir.list().toList();
        for (final epubFile in epubFiles) {
          if (epubFile is File &&
              !epubOriginNames.contains(epubFile.uri.pathSegments.last)) {
            await epubFile.delete();
            print('删除无效 EPUB 缓存: ${epubFile.uri.pathSegments.last}');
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

      print('无效缓存已清除');
    } catch (e) {
      print('清除无效缓存失败: $e');
    }
  }

  /// 清除漫画缓存（对应原项目 clearComicCache Line 126-158）
  ///
  /// 基于imageRetainNum/preDownloadNum的选择性清理：
  /// - 只处理漫画（isImage）书籍
  /// - imageRetainNum为0时不清除已缓存数据
  /// - 向前保留imageRetainNum章，向后保留preDownloadNum章
  /// - 保留范围内的图片，删除范围外的图片
  static Future<void> clearComicCache(Book book) async {
    try {
      // 只处理漫画，imageRetainNum为0时不清除已缓存数据
      if (!book.isImage || AppConfig().imageRetainNum == 0) {
        return;
      }

      // 向前保留设定数量，向后保留预下载数量
      final startIndex = book.durChapterIndex - AppConfig().imageRetainNum;
      final endIndex = book.durChapterIndex + AppConfig().preDownloadNum;

      // 获取需要保留章节的图片信息
      final chapterList = await appDb.bookChapterDao.getChapterListWithRange(
        book.bookUrl,
        startIndex < 0 ? 0 : startIndex,
        endIndex,
      );

      final imgNames = <String>{};
      for (final chapter in chapterList) {
        final content = await getContent(book, chapter);
        if (content != null) {
          final imgPattern = RegExp(
            r'<img[^>]*src\s*=\s*["\x27]?([^"\x27>\s]+)["\x27]?[^>]*>',
            caseSensitive: false,
          );
          for (final match in imgPattern.allMatches(content)) {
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
      print('清除${book.name}漫画缓存失败: $e');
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
  static Future<void> delContent(Book book, BookChapter bookChapter) async {
    try {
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

      print('已删除章节缓存: ${bookChapter.title}');
    } catch (e) {
      print('BookHelp.delContent - 删除章节缓存失败: $e');
    }
  }

  /// 设置是否禁用正文的去除重复标题（对应原项目 setRemoveSameTitle Line 438-459）
  ///
  /// [book] 书籍对象
  /// [bookChapter] 章节对象
  /// [removeSameTitle] 是否去除重复标题
  static Future<void> setRemoveSameTitle(
    Book book,
    BookChapter bookChapter,
    bool removeSameTitleFlag,
  ) async {
    try {
      final fileName = bookChapter.getFileName(suffix: 'nr');
      final appDocDir = await getApplicationDocumentsDirectory();
      final nrFilePath = path.join(
        appDocDir.path,
        'legado',
        cacheFolderName,
        _getBookFolderName(book),
        fileName,
      );

      if (removeSameTitleFlag) {
        // 启用去除重复标题：删除标记文件
        final nrFile = File(nrFilePath);
        if (await nrFile.exists()) {
          await nrFile.delete();
        }
      } else {
        // 禁用去除重复标题：创建标记文件
        final nrFile = File(nrFilePath);
        if (!await nrFile.exists()) {
          await nrFile.parent.create(recursive: true);
          await nrFile.writeAsString('');
        }
      }
    } catch (e) {
      print('BookHelp.setRemoveSameTitle - 设置失败: $e');
    }
  }

  /// 获取是否去除重复标题（对应原项目 removeSameTitle Line 464-472）
  ///
  /// [book] 书籍对象
  /// [bookChapter] 章节对象
  ///
  /// 返回: 是否去除重复标题（标记文件不存在时返回true）
  static Future<bool> removeSameTitle(Book book, BookChapter bookChapter) async {
    try {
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
    } catch (e) {
      print('BookHelp.removeSameTitle - 获取失败: $e');
      return true;
    }
  }
}
