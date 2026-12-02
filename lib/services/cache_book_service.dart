/// 书籍缓存服务 - 对应原 Android 项目的 service/CacheBookService.kt
///
/// 负责后台缓存**网络书籍**章节内容
///
/// 注意：本地书籍不需要缓存，因为内容已在文件中，只需解析即可
/// （对应原项目 CacheBook.start() 中的 if (!book.isLocal) 检查）
library;

import 'package:legava/generated/i18n_keys.dart';
import 'dart:async';
import 'dart:convert'; // JsonEncoder, JsonDecoder, base64Decode
import 'dart:io';
import 'dart:typed_data'; // Uint8List
import 'package:dio/dio.dart'; // Dio, Options, ResponseType
import 'package:path/path.dart' as path;
import 'package:wakelock_plus/wakelock_plus.dart';
import '../../data/entities/book.dart';
import '../../data/entities/book_chapter.dart';
import '../../data/app_database.dart'; // appDb
import '../../constants/constants.dart'; // BookType
// AppPattern.imgPattern
import '../../helpers/config/app_config.dart'; // AppConfig
import '../../helpers/http/http_helper.dart'; // HttpHelper
import '../../utils/md5_utils.dart'; // MD5Utils
import '../../utils/network_utils.dart'; // NetworkUtils.getAbsoluteURL
import '../../utils/url_utils.dart'; // UrlUtils
import '../../utils/js_engine/js_engine_manager.dart'; // JsEngineManager
import '../../utils/app_paths.dart'; // AppPaths
import '../view_models/web_book.dart'; // WebBook
import '../../utils/app_i18n.dart';
import 'package:legava/helpers/js_bridge.dart'; // JsBridge
import 'package:legava/helpers/js_packages.dart'; // JsPackages（Packages.* 兼容层）
import 'package:legava/helpers/js_source_runtime.dart'; // SourceJsExtensions / source 绑定
import 'package:legava/models/analyze_rule/java_bindings.dart'; // kJavaObjectScript

/// 缓存任务状态
enum CacheTaskStatus {
  waiting, // 等待中
  caching, // 缓存中
  completed, // 已完成
  failed, // 失败
  paused, // 已暂停
  cancelled, // 已取消
}

/// 缓存任务
class CacheTaskItem {
  /// 书籍
  final Book book;

  /// 章节列表
  final List<BookChapter> chapters;

  /// 当前章节索引
  int currentIndex;

  /// 成功缓存数
  int successCount;

  /// 失败数
  int failCount;

  /// 状态
  CacheTaskStatus status;

  /// 错误信息
  String? error;

  /// 开始时间
  DateTime? startTime;

  /// 结束时间
  DateTime? endTime;

  CacheTaskItem({
    required this.book,
    required this.chapters,
    this.currentIndex = 0,
    this.successCount = 0,
    this.failCount = 0,
    this.status = CacheTaskStatus.waiting,
    this.error,
    this.startTime,
    this.endTime,
  });

  /// 获取进度百分比
  double get progressPercent {
    if (chapters.isEmpty) return 0.0;
    return currentIndex / chapters.length * 100;
  }

  /// 获取成功率
  double get successRate {
    if (currentIndex == 0) return 0.0;
    return successCount / currentIndex * 100;
  }

  /// 预计剩余时间（秒）
  int get estimatedRemainingSeconds {
    if (startTime == null || currentIndex == 0) return 0;

    final elapsed = DateTime.now().difference(startTime!).inSeconds;
    final avgTimePerChapter = elapsed / currentIndex;
    final remaining = chapters.length - currentIndex;

    return (avgTimePerChapter * remaining).round();
  }
}

/// 书籍缓存服务
class CacheBookService {
  static final CacheBookService _instance = CacheBookService._internal();
  factory CacheBookService() => _instance;
  CacheBookService._internal();

  final Map<String, CacheTaskItem> _tasks = {};
  Timer? _checkTimer;
  bool _isRunning = false;

  /// 并发控制信号量（对应原项目 CacheBookService 的线程池）
  int _activeDownloads = 0;

  /// 正在跑批量正文的任务（对应上游 CacheBook.download 的批量分支）
  ///
  /// 批量阶段内不并行下发单章任务，避免同一章被两种方式重复下载。
  final Set<String> _batchPhase = <String>{};

  /// 最大并发数（对应原项目 AppConfig.threadCount，对齐 check_source_service.dart）
  int get _maxConcurrent => AppConfig.instance.threadCount;

  /// 图片下载互斥锁映射表（对应原项目 BookHelp.downloadImages）
  /// 防止同一张图片被多次下载
  final Map<String, Completer<void>> _imageDownloadLocks = {};

  /// 所有任务
  Map<String, CacheTaskItem> get tasks => Map.unmodifiable(_tasks);

  /// 是否正在运行
  bool get isRunning => _isRunning;

  /// 活跃任务数
  int get activeTaskCount =>
      _tasks.values.where((t) => t.status == CacheTaskStatus.caching).length;

  /// 启动服务
  ///
  /// 启动缓存下载服务，同时启用 wakelock 防止应用休眠
  /// （对应原项目 CacheBookService 作为前台服务运行）
  void start() {
    if (_isRunning) return;

    _isRunning = true;

    // 启用 wakelock 防止应用休眠（对应原项目前台服务保持应用运行）
    unawaited(WakelockPlus.enable());

    // 定期检查任务状态
    _checkTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      try {
        unawaited(_processTasks());
      } catch (e) {
        // 异常时调用 stop() 释放 Wakelock，防止永远不释放
        AppLog().put('缓存下载出错', error: e);
        stop();
      }
    });
  }

  /// 停止服务
  ///
  /// 停止缓存下载服务，同时禁用 wakelock
  void stop() {
    _isRunning = false;
    _checkTimer?.cancel();
    _checkTimer = null;

    // 禁用 wakelock（对应原项目停止前台服务）
    unawaited(WakelockPlus.disable());
  }

  /// 添加缓存任务
  ///
  /// 注意：只支持网络书籍，本地书籍不需要缓存
  Future<void> addTask(Book book, List<BookChapter> chapters) async {
    // 对应原项目 CacheBook.start() 中的 if (!book.isLocal) 检查
    if (BookType.hasType(book.type, BookType.local)) {
      throw Exception('本地书籍不需要缓存，内容已在文件中');
    }

    if (_tasks.containsKey(book.bookUrl)) {
      throw Exception('该书已在缓存队列中');
    }

    final task = CacheTaskItem(
      book: book,
      chapters: chapters,
      startTime: DateTime.now(),
    );

    _tasks[book.bookUrl] = task;
  }

  /// 开始缓存
  Future<void> startCache(String bookUrl) async {
    final task = _tasks[bookUrl];
    if (task == null) {
      throw Exception('任务不存在');
    }

    if (task.status == CacheTaskStatus.caching) {
      throw Exception('任务已在运行');
    }

    task.status = CacheTaskStatus.caching;

    // 批量正文优先（对应上游 CacheBook.download 的 supportContentBatch 分支）：
    // 书源支持时先用 contentBatch 一次性取多章，未回存的章节再退回单章下载。
    unawaited(_runBatchPhase(task));
  }

  /// 批量正文阶段（对应上游 runBatch）
  ///
  /// 反复取 `contentBatchSize()` 章交给 `WebBook.getContentBatchAwait`：
  /// 书源在规则里调用 `java.cacheContent` 回存，返回的是**未回存**的章节，
  /// 这些章节退回单章下载流程。
  Future<void> _runBatchPhase(CacheTaskItem task) async {
    _batchPhase.add(task.book.bookUrl);
    try {
      final source = await appDb.bookSourceDao.getBookSource(task.book.origin);
      if (source == null || !source.supportContentBatch()) return;

      final size = source.contentBatchSize();
      while (task.status == CacheTaskStatus.caching) {
        final pending = <BookChapter>[];
        for (final chapter in task.chapters.skip(task.currentIndex)) {
          if (pending.length >= size) break;
          // 卷章节与已有内容的不进批（对齐上游过滤条件）
          if (chapter.isVolume) continue;
          if (await _hasContent(task.book, chapter)) continue;
          pending.add(chapter);
        }
        // 至少需要 2 章才值得走批量（上游同）
        if (pending.length < 2) return;

        final List<BookChapter> missing;
        try {
          missing =
              await WebBook.getContentBatchAwait(source, task.book, pending);
        } catch (e) {
          // 与上游一致：脚本可能已保存了部分章节，失败就退回单章
          AppLog().put('批量下载失败，未完成章节退回单章下载', error: e);
          return;
        }

        final savedIndexes = <int>{
          for (final chapter in pending)
            if (!missing.any((m) => m.index == chapter.index)) chapter.index,
        };
        if (savedIndexes.isEmpty) return; // 一章都没回存 → 交给单章流程

        for (final chapter in pending) {
          if (!savedIndexes.contains(chapter.index)) continue;
          postEvent(
            EventBus.saveContent,
            {'book': task.book, 'chapter': chapter},
          );
          task.successCount++;
        }
        _advancePastSaved(task, savedIndexes);
      }
    } finally {
      _batchPhase.remove(task.book.bookUrl);
    }
  }

  /// 把 currentIndex 推进到「已批量保存的章节」之后
  void _advancePastSaved(CacheTaskItem task, Set<int> savedIndexes) {
    while (task.currentIndex < task.chapters.length) {
      final chapter = task.chapters[task.currentIndex];
      if (savedIndexes.contains(chapter.index) || chapter.isVolume) {
        task.currentIndex++;
        continue;
      }
      break;
    }
  }

  /// 暂停缓存
  void pauseCache(String bookUrl) {
    final task = _tasks[bookUrl];
    if (task != null && task.status == CacheTaskStatus.caching) {
      task.status = CacheTaskStatus.paused;
    }
  }

  /// 恢复缓存
  void resumeCache(String bookUrl) {
    final task = _tasks[bookUrl];
    if (task != null && task.status == CacheTaskStatus.paused) {
      task.status = CacheTaskStatus.caching;
    }
  }

  /// 取消缓存
  void cancelCache(String bookUrl) {
    final task = _tasks[bookUrl];
    if (task != null) {
      task.status = CacheTaskStatus.cancelled;
      task.endTime = DateTime.now();
    }
  }

  /// 移除任务
  void removeTask(String bookUrl) {
    _tasks.remove(bookUrl);
  }

  /// 清除已完成任务
  void clearCompleted() {
    _tasks.removeWhere(
      (key, task) =>
          task.status == CacheTaskStatus.completed ||
          task.status == CacheTaskStatus.failed ||
          task.status == CacheTaskStatus.cancelled,
    );
  }

  /// 处理任务（并发控制版本）
  ///
  /// 对应原项目 CacheBookService 使用线程池并发下载
  /// 使用 _maxConcurrent 控制同时下载的章节数
  Future<void> _processTasks() async {
    for (final entry in _tasks.entries) {
      final task = entry.value;

      if (task.status != CacheTaskStatus.caching) continue;

      if (task.currentIndex >= task.chapters.length) {
        task.status = CacheTaskStatus.completed;
        task.endTime = DateTime.now();
        continue;
      }

      // 批量正文阶段内不下发单章任务（避免同一章重复下载）
      if (_batchPhase.contains(task.book.bookUrl)) continue;

      // 并发控制：如果活跃下载数已达上限，跳过本次
      if (_activeDownloads >= _maxConcurrent) continue;

      try {
        final chapter = task.chapters[task.currentIndex];

        // 占用并发槽位
        _activeDownloads++;

        // 异步下载章节（不等待完成，实现并发）
        unawaited(_downloadChapterConcurrent(task, chapter));
      } catch (e) {
        task.failCount++;
        task.error = e.toString();

        // 连续失败5次则标记为失败
        if (task.failCount >= 5) {
          task.status = CacheTaskStatus.failed;
          task.endTime = DateTime.now();
        }
      }
    }
  }

  /// 并发下载单个章节
  Future<void> _downloadChapterConcurrent(
    CacheTaskItem task,
    BookChapter chapter,
  ) async {
    try {
      // 对应原项目 CacheBookModel.download() 的逻辑
      String? content;

      // 1. 检查是否已有内容（对应 BookHelp.hasContent）
      if (await _hasContent(task.book, chapter)) {
        // 已有内容，跳过
        content = AppI18n.t('cache_chapter_already_cached');
      } else {
        // 2. 从网络获取章节内容（对应 WebBook.getContent）
        content = await _getWebBookContent(task.book, chapter);
      }

      // 3. 保存章节内容到文件系统（对应 BookHelp.saveText）
      if (content != null && content.isNotEmpty) {
        await _saveContent(task.book, chapter, content);
      }

      task.currentIndex++;
      task.successCount++;
    } catch (e) {
      task.failCount++;
      task.error = e.toString();

      // 连续失败5次则标记为失败
      if (task.failCount >= 5) {
        task.status = CacheTaskStatus.failed;
        task.endTime = DateTime.now();
      }
    } finally {
      // 释放并发槽位
      _activeDownloads--;
    }
  }

  /// 检查章节是否已有内容（对应原项目 BookHelp.hasContent）
  ///
  /// 检查文件系统中是否已存在该章节的缓存文件
  Future<bool> _hasContent(Book book, BookChapter chapter) async {
    try {
      final cacheFile = await _getCacheFilePath(book, chapter);
      return await cacheFile.exists();
    } catch (e) {
      return false;
    }
  }

  /// 获取网络书籍章节内容（对应原项目 WebBook.getContent）
  ///
  /// 使用 WebBook.getContentAwait 从书源获取章节内容
  Future<String?> _getWebBookContent(Book book, BookChapter chapter) async {
    try {
      // 1. 获取书源
      final bookSource = await appDb.bookSourceDao.getBookSource(book.origin);
      if (bookSource == null) {
        return I18nFmt.cacheSourceNotFoundArg(book.origin);
      }

      // 2. 使用 WebBook 获取章节内容
      final content = await WebBook.getContentAwait(
        bookSource,
        book,
        chapter,
        needSave: false, // 缓存服务自己保存
      );

      return content;
    } catch (e) {
      return I18nFmt.cacheGetContentFailedArg(e);
    }
  }

  /// 保存章节内容到文件系统（对应原项目 BookHelp.saveText）
  ///
  /// 保存路径: downloadDir/cacheFolderName/book.getFolderName()/bookChapter.getFileName()
  Future<void> _saveContent(
    Book book,
    BookChapter chapter,
    String content,
  ) async {
    try {
      final cacheFile = await _getCacheFilePath(book, chapter);

      // 创建目录（如果不存在）
      await cacheFile.parent.create(recursive: true);

      // 写入文件
      await cacheFile.writeAsString(content, flush: true);

      // 下载并保存图片（对应 BookHelp.saveImages）
      await _saveImages(book, chapter, content);
    } catch (e) {
      throw Exception('保存章节内容失败: $e');
    }
  }

  /// 获取缓存文件路径
  ///
  /// 对应原项目: downloadDir.getFile(cacheFolderName, book.getFolderName(), bookChapter.getFileName())
  Future<File> _getCacheFilePath(Book book, BookChapter chapter) async {
    // 构建路径: <AppPaths.cacheDir>/book_folder/chapter_file.txt
    final cacheDir = path.join(
      await AppPaths.cacheDir, // 对应原项目的 cacheFolderName
      _getBookFolderName(book),
    );

    final fileName = _getChapterFileName(chapter);
    return File(path.join(cacheDir, fileName));
  }

  /// 获取书籍文件夹名称（对应原项目 Book.getFolderName）
  String _getBookFolderName(Book book) {
    // 调用 Book 实体的 getFolderName 方法（对应原项目 Line 309-316）
    return book.getFolderName();
  }

  /// 获取章节文件名（对应原项目 BookChapter.getFileName）
  String _getChapterFileName(BookChapter chapter) {
    // 调用 BookChapter 实体的 getFileName 方法（对应原项目 Line 164-167）
    return chapter.getFileName(suffix: 'txt');
  }

  /// 获取任务统计
  Map<String, dynamic> getStatistics() {
    int total = _tasks.length;
    int caching = 0;
    int completed = 0;
    int failed = 0;
    int paused = 0;
    int waiting = 0;

    for (final task in _tasks.values) {
      switch (task.status) {
        case CacheTaskStatus.caching:
          caching++;
          break;
        case CacheTaskStatus.completed:
          completed++;
          break;
        case CacheTaskStatus.failed:
          failed++;
          break;
        case CacheTaskStatus.paused:
          paused++;
          break;
        case CacheTaskStatus.waiting:
          waiting++;
          break;
        case CacheTaskStatus.cancelled:
          break;
      }
    }

    return {
      'total': total,
      'caching': caching,
      'completed': completed,
      'failed': failed,
      'paused': paused,
      'waiting': waiting,
    };
  }

  /// 释放资源
  void dispose() {
    stop();
    _tasks.clear();
  }

  // ==================== 图片缓存相关方法（对应原项目 BookHelp.saveImages） ====================

  /// 下载并保存章节内容中的所有图片（对应原项目 BookHelp.saveImages）
  ///
  /// [book] 书籍对象
  /// [chapter] 章节对象
  /// [content] 章节内容（HTML）
  Future<void> _saveImages(
    Book book,
    BookChapter chapter,
    String content,
  ) async {
    try {
      // 1. 提取所有图片 URL
      final imageUrls = _extractImageUrls(chapter.url, content);

      if (imageUrls.isEmpty) {
        return; // 没有图片，直接返回
      }

      // 2. 并发下载图片（限制并发数为 3，避免过多请求）
      const concurrency = 3;
      for (int i = 0; i < imageUrls.length; i += concurrency) {
        final batch = imageUrls.sublist(
          i,
          i + concurrency > imageUrls.length
              ? imageUrls.length
              : i + concurrency,
        );

        await Future.wait(
          batch.map((imageUrl) => _saveSingleImage(book, imageUrl)),
        );
      }
    } catch (e) {
      // 图片下载失败不影响章节内容缓存，只记录错误
      AppLog().put('图片下载错误', error: e);
    }
  }

  /// 从章节内容中提取所有图片 URL（对应原项目 BookHelp.flowImages）
  ///
  /// [baseUrl] 章节 URL（用于解析相对路径）
  /// [content] 章节内容（HTML）
  /// 返回：绝对 URL 列表
  List<String> _extractImageUrls(String baseUrl, String content) {
    final urls = <String>[];
    final matches = AppPattern.imgPattern.allMatches(content);

    for (final match in matches) {
      if (match.groupCount >= 1) {
        final src = match.group(1);
        if (src != null && src.isNotEmpty) {
          // 转换为绝对 URL
          final absoluteUrl = NetworkUtils.getAbsoluteURL(baseUrl, src);
          urls.add(absoluteUrl);
        }
      }
    }

    return urls;
  }

  /// 下载并保存单张图片（对应原项目 BookHelp.saveImage）
  ///
  /// [book] 书籍对象
  /// [imageUrl] 图片 URL
  Future<void> _saveSingleImage(Book book, String imageUrl) async {
    // 1. 检查图片是否已存在
    final imageFile = await _getImageFile(book, imageUrl);
    if (await imageFile.exists()) {
      return; // 图片已存在，跳过
    }

    // 2. 互斥锁：防止同一张图片被多次下载（对应原项目 Mutex）
    Completer<void>? existingLock;

    // 检查是否已有下载任务在运行
    if (_imageDownloadLocks.containsKey(imageUrl)) {
      // 已有下载任务在运行，等待完成
      existingLock = _imageDownloadLocks[imageUrl];
      await existingLock!.future;
      return;
    }

    // 创建新的锁
    final newLock = Completer<void>();
    _imageDownloadLocks[imageUrl] = newLock;

    try {
      // 3. 再次检查图片是否已存在（双重检查）
      if (await imageFile.exists()) {
        return;
      }

      // 4. 创建目录（如果不存在）
      await imageFile.parent.create(recursive: true);

      // 5. 使用 Dio 直接下载图片（获取字节数据）
      final dio = HttpHelper().dio; // 获取内部 Dio 实例
      final response = await dio.get<List<int>>(
        imageUrl,
        options: Options(responseType: ResponseType.bytes),
      );

      if (response.data == null || response.data!.isEmpty) {
        throw Exception('图片下载失败：响应数据为空');
      }

      var bytes = response.data!;

      // 6. 图片解密（对应原项目 ImageUtils.decode）
      // 某些网站的图片被加密，需要根据书源的 imageDecode 规则进行解密
      final decodedBytes = await _decodeImage(book, imageUrl, bytes);

      if (decodedBytes != null) {
        bytes = decodedBytes;
      } else {
        // 解密失败，记录日志但仍使用原数据
        AppLog().put('图片解密失败，使用原数据 [$imageUrl]');
      }

      // 7. 验证图片有效性（可选）
      if (!_checkImage(bytes)) {
        AppLog().put('图片数据可能异常 [$imageUrl]');
      }

      // 8. 保存图片到文件
      await imageFile.writeAsBytes(bytes, flush: true);

      // 9. 发送 EventBus 通知（对应原项目 postEvent(EventBus.SAVE_CONTENT)）
      postEvent(EventBus.saveContent, {'book': book, 'imageUrl': imageUrl});
    } catch (e) {
      // 单个图片下载失败不影响其他图片，只记录错误
      AppLog().put('图片下载错误 [$imageUrl]', error: e);
    } finally {
      // 10. 释放互斥锁
      _imageDownloadLocks.remove(imageUrl);
      newLock.complete();
    }
  }

  /// 验证图片数据是否有效
  ///
  /// [bytes] 图片字节数据
  /// 返回：true 表示有效，false 表示可能损坏
  bool _checkImage(List<int> bytes) {
    if (bytes.isEmpty) return false;

    // 检查常见图片格式的魔数（Magic Number）
    // JPEG: FF D8 FF
    // PNG: 89 50 4E 47
    // GIF: 47 49 46 38
    // WebP: 52 49 46 46 ... 57 45 42 50

    if (bytes.length >= 3 &&
        bytes[0] == 0xFF &&
        bytes[1] == 0xD8 &&
        bytes[2] == 0xFF) {
      return true; // JPEG
    }

    if (bytes.length >= 4 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return true; // PNG
    }

    if (bytes.length >= 4 &&
        bytes[0] == 0x47 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x38) {
      return true; // GIF
    }

    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return true; // WebP
    }

    // 无法识别格式，假设有效（避免误判）
    return true;
  }

  /// 图片解密（对应原项目 ImageUtils.decode）
  ///
  /// 某些网站的图片被加密，需要根据书源的 imageDecode 规则进行解密
  ///
  /// [book] 书籍对象
  /// [imageUrl] 图片 URL
  /// [bytes] 原始字节数据
  /// [isCover] 是否为封面图片（决定使用哪个解密规则）
  /// 返回：解密后的字节数据，如果不需要解密或解密失败则返回 null
  Future<List<int>?> _decodeImage(
    Book book,
    String imageUrl,
    List<int> bytes, {
    bool isCover = false,
  }) async {
    try {
      // 1. 获取书源
      final bookSource = await appDb.bookSourceDao.getBookSource(book.origin);
      if (bookSource == null) {
        return null; // 没有书源，无法解密
      }

      // 2. 获取解密规则（对应原项目 getRuleJs）
      String? ruleJs;
      if (isCover) {
        // 封面图片使用 coverDecodeJs
        ruleJs = bookSource.coverDecodeJs;
      } else {
        // 章节内容图片使用 contentRule.imageDecode
        ruleJs = bookSource.getContentRule().imageDecode;
      }

      // 3. 如果没有解密规则，直接返回 null（表示不需要解密）
      if (ruleJs == null || ruleJs.isEmpty) {
        return null;
      }

      // 4. 使用 JS 引擎执行解密脚本（对应原项目 source.evalJS）
      final manager = await JsEngineManager.create();
      final engine = manager.createEngine('image_decode', source: bookSource);

      // 补上兼容性绑定。
      //
      // createEngine 只注册了 java.* 的底层桥，没有注入 Packages.* /
      // java 对象 / source 对象。而 imageDecode 脚本普遍用
      // JavaImporter + android.graphics.* 或 java.md5Encode，
      // 缺这些绑定时脚本第一行就 ReferenceError，解密直接失败。
      final jsExt = SourceJsExtensions(bookSource);
      final bridge = JsBridge(engine, jsExt: jsExt);
      JsPackages.registerTo(bridge);
      engine.evaluate(JsPackages.jsSource);
      JsPackages.injectMissingOwner(engine, bookSource.bookSourceUrl);
      engine.evaluate(kJavaObjectScript);
      registerSourceApiBindings(bridge, bookSource);
      engine.evaluate(buildSourceObjectScript(bookSource));

      try {
        // 5. 注入变量到 JS 上下文
        // 将 book 对象转换为 JSON
        final bookJson = _bookToJson(book);

        // 将字节数组转换为 JS Uint8Array
        final bytesArray = bytes.map((b) => b.toString()).join(',');

        // 注入变量
        engine.evaluate('''
          var book = $bookJson;
          var result = new Uint8Array([$bytesArray]);
          var src = "$imageUrl";
        ''');

        // 6. 执行解密脚本
        final jsResult = engine.evaluate(ruleJs);

        // 7. 解析结果（JS 返回的应该是 Uint8Array 或 Array）
        if (jsResult.isError) {}
        // 8. 将 JS 结果转换为 Dart List<int>
        final decodedBytes = _parseJsResult(jsResult);
        return decodedBytes;
      } finally {
        // 9. 清理资源
        await manager.dispose();
      }
    } catch (e) {
      AppLog().put('图片解密异常 [$imageUrl]', error: e);
      return null; // 解密失败返回 null，使用原数据
    }
  }

  /// 将 Book 对象转换为 JSON 字符串（用于注入到 JS 上下文）
  String _bookToJson(Book book) {
    // 只转换必要的字段，避免过大
    final Map<String, dynamic> json = {
      'name': book.name,
      'author': book.author,
      'origin': book.origin,
      'bookUrl': book.bookUrl,
    };

    // 使用 dart:convert 进行序列化
    try {
      return const JsonEncoder().convert(json);
    } catch (e) {
      return '{}';
    }
  }

  /// 解析 JS 执行结果为 Dart List< int >
  ///
  /// [jsResult] JS 执行结果
  /// 返回：解码后的字节数组，如果解析失败则返回 null
  List<int>? _parseJsResult(dynamic jsResult) {
    try {
      // flutter_js 的结果可能是多种类型：
      // 1. stringResult - 字符串形式的结果
      // 2. rawResult - 原始结果（可能是 Uint8Array）

      if (jsResult.stringResult.isNotEmpty) {
        // 尝试从字符串解析
        final str = jsResult.stringResult;

        // 如果是 JSON 数组格式 "[1,2,3,...]"
        if (str.startsWith('[') && str.endsWith(']')) {
          final List<dynamic> list = const JsonDecoder().convert(str);
          return list.map((e) => e as int).toList();
        }

        // 如果是 base64 编码
        if (str.length > 100 && !str.contains('error')) {
          try {
            return base64Decode(str);
          } catch (_) {
            // 不是 base64，继续其他解析方式
          }
        }
      }

      // 如果有 rawResult，尝试直接访问
      if (jsResult.rawResult != null) {
        // 某些情况下 rawResult 可能是 Uint8List
        if (jsResult.rawResult is Uint8List) {
          return (jsResult.rawResult as Uint8List).toList();
        }
      }

      // 无法解析，返回 null
      return null;
    } catch (e) {
      AppLog().put('下载章节失败', error: e);
      return null;
    }
  }

  /// 获取图片缓存文件路径（对应原项目 BookHelp.getImage）
  ///
  /// 路径格式: `AppPaths.cacheDir`/book_folder/images/{md5}.{suffix}
  Future<File> _getImageFile(Book book, String imageUrl) async {
    // 计算图片文件名的 MD5
    final md5Hash = MD5Utils.md5Encode16(imageUrl);

    // 获取图片后缀（jpg, png, gif 等）
    final suffix = _getImageSuffix(imageUrl);

    // 构建路径: <AppPaths.cacheDir>/book_folder/images/md5.suffix
    final cacheDir = path.join(
      await AppPaths.cacheDir, // 对应原项目的 cacheFolderName
      _getBookFolderName(book),
      'images', // 对应原项目的 cacheImageFolderName
    );

    return File(path.join(cacheDir, '$md5Hash.$suffix'));
  }

  /// 获取图片文件后缀（对应原项目 BookHelp.getImageSuffix → UrlUtil.getSuffix）
  ///
  /// 委托给 [UrlUtils.getSuffix] 正确解析 URL 路径部分获取真实后缀。
  String _getImageSuffix(String imageUrl) {
    return UrlUtils.getSuffix(imageUrl, 'jpg');
  }
}

/// 全局缓存服务实例
final cacheBookService = CacheBookService();
