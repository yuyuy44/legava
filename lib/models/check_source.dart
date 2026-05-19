/// 书源校验配置类 - 100% 对齐原 Android 项目的 CheckSource.kt
///
/// 管理书源校验的配置项，包括：
/// - 校验关键词
/// - 超时时间
/// - 校验项目（搜索、发现、详情、分类、正文）
/// - 配置的保存和加载
library;

import 'dart:async'; // TimeoutException
import '../data/entities/cache.dart';
import '../data/entities/book_source.dart'; // BookSource
import '../data/entities/book.dart'; // Book
import '../data/app_database.dart'; // appDb
import '../models/web_book/web_book.dart'; // WebBook
import '../constants/book_source_type.dart'; // BookSourceType
import 'debug.dart';

/// 书源校验配置
class CheckSource {
  /// 校验关键词
  static String keyword = '我的';

  /// 超时时间（毫秒），默认 180 秒
  static int timeout = 180000;

  /// 是否校验搜索
  static bool checkSearch = true;

  /// 是否校验发现
  static bool checkDiscovery = true;

  /// 是否校验详情
  static bool checkInfo = true;

  /// 是否校验分类
  static bool checkCategory = true;

  /// 是否校验正文
  static bool checkContent = true;

  /// 初始化配置（从缓存加载）
  static Future<void> init() async {
    final cacheDao = appDb.cacheDao;

    // 加载超时时间
    final timeoutCache = await cacheDao.get('checkSourceTimeout');
    if (timeoutCache != null && timeoutCache.value.value != null) {
      timeout = int.tryParse(timeoutCache.value.value!) ?? 180000;
    }

    // 加载校验项目配置
    final searchCache = await cacheDao.get('checkSearch');
    if (searchCache != null && searchCache.value.value != null) {
      checkSearch = searchCache.value.value!.toLowerCase() == 'true';
    }

    final discoveryCache = await cacheDao.get('checkDiscovery');
    if (discoveryCache != null && discoveryCache.value.value != null) {
      checkDiscovery = discoveryCache.value.value!.toLowerCase() == 'true';
    }

    final infoCache = await cacheDao.get('checkInfo');
    if (infoCache != null && infoCache.value.value != null) {
      checkInfo = infoCache.value.value!.toLowerCase() == 'true';
    }

    final categoryCache = await cacheDao.get('checkCategory');
    if (categoryCache != null && categoryCache.value.value != null) {
      checkCategory = categoryCache.value.value!.toLowerCase() == 'true';
    }

    final contentCache = await cacheDao.get('checkContent');
    if (contentCache != null && contentCache.value.value != null) {
      checkContent = contentCache.value.value!.toLowerCase() == 'true';
    }
  }

  /// 保存配置到缓存
  static Future<void> putConfig() async {
    final cacheDao = appDb.cacheDao;

    await cacheDao.insert(
      cache: Cache(
        key: 'checkSourceTimeout',
        value: timeout.toString(),
        deadline: 0,
      ).toCompanion(),
    );

    await cacheDao.insert(
      cache: Cache(
        key: 'checkSearch',
        value: checkSearch.toString(),
        deadline: 0,
      ).toCompanion(),
    );

    await cacheDao.insert(
      cache: Cache(
        key: 'checkDiscovery',
        value: checkDiscovery.toString(),
        deadline: 0,
      ).toCompanion(),
    );

    await cacheDao.insert(
      cache: Cache(
        key: 'checkInfo',
        value: checkInfo.toString(),
        deadline: 0,
      ).toCompanion(),
    );

    await cacheDao.insert(
      cache: Cache(
        key: 'checkCategory',
        value: checkCategory.toString(),
        deadline: 0,
      ).toCompanion(),
    );

    await cacheDao.insert(
      cache: Cache(
        key: 'checkContent',
        value: checkContent.toString(),
        deadline: 0,
      ).toCompanion(),
    );
  }

  /// 获取配置摘要
  static String get summary {
    return _upSummary();
  }

  /// 更新摘要信息
  static String _upSummary() {
    var checkItem = '';

    if (checkSearch) {
      checkItem = '$checkItem 搜索';
    }

    if (checkDiscovery) {
      checkItem = '$checkItem 发现';
    }

    if (checkInfo) {
      checkItem = '$checkItem 详情';
    }

    if (checkCategory) {
      checkItem = '$checkItem 分类';
    }

    if (checkContent) {
      checkItem = '$checkItem 正文';
    }

    final timeoutSeconds = (timeout / 1000).toString();

    return '超时: $timeoutSeconds秒, 校验项目:$checkItem';
  }

  /// 启动书源校验服务（对应原项目 CheckSourceService.check Line 99-132）
  ///
  /// [sourceUrls] 要校验的书源 URL 列表
  static Future<void> start(List<String> sourceUrls) async {
    // 1. 设置校验模式（对应原项目 Debug.startChecking）
    Debug.isChecking = true;

    print('CheckSource.start - 开始校验 ${sourceUrls.length} 个书源');

    // 2. 对每个书源执行校验（对应原项目 Line 104-131）
    for (final sourceUrl in sourceUrls) {
      try {
        // 2.1 开始校验（对应原项目 Debug.startChecking Line 155）
        Debug.startChecking(sourceUrl);

        print('CheckSource.start - 校验书源: $sourceUrl');

        // 2.2 获取书源实体
        final bookSourceDao = appDb.bookSourceDao;
        final bookSource = await bookSourceDao.getBookSource(sourceUrl);

        if (bookSource == null) {
          print('CheckSource.start - 书源不存在: $sourceUrl');
          Debug.updateFinalMessage(sourceUrl, '书源不存在');
          continue;
        }

        // 2.3 移除无效分组和错误注释（对应原项目 Line 156-157）
        bookSource.removeInvalidGroups();
        bookSource.removeErrorComment();

        // 2.4 执行实际校验逻辑（对应原项目 doCheckSource Line 154-196）
        await _doCheckSource(bookSource);

        // 2.5 更新最终消息（对应原项目 Line 140）
        Debug.updateFinalMessage(sourceUrl, '校验成功');
        print('CheckSource.start - 书源校验成功: $sourceUrl');
      } catch (e) {
        print('CheckSource.start - 书源校验失败: $sourceUrl, 错误: $e');

        // 2.6 处理校验失败（对应原项目 Line 141-150）
        String errorMessage;
        final errorStr = e.toString().toLowerCase();
        if (errorStr.contains('timeout') || errorStr.contains('超时')) {
          errorMessage = '校验超时';
        } else if (errorStr.contains('js')) {
          errorMessage = 'js失效';
        } else {
          errorMessage = '网站失效';
        }

        Debug.updateFinalMessage(sourceUrl, '校验失败:$errorMessage');
      }
    }

    // 3. 完成校验（对应原项目 Debug.finishChecking Line 93）
    Debug.finishChecking();
    print('CheckSource.start - 所有书源校验完成');
  }

  /// 执行实际校验逻辑（对应原项目 CheckSourceService.doCheckSource Line 154-196）
  ///
  /// [bookSource] 要校验的书源
  static Future<void> _doCheckSource(BookSource bookSource) async {
    // 1. 校验搜索书籍（对应原项目 Line 158-173）
    if (checkSearch) {
      print('CheckSource._doCheckSource - 开始校验搜索功能');

      // 1.1 获取校验关键词（对应原项目 Line 160）
      final searchWord = bookSource.getCheckKeyword(keyword);

      // 1.2 检查搜索 URL 是否为空（对应原项目 Line 161）
      if (bookSource.searchUrl != null && bookSource.searchUrl!.isNotEmpty) {
        bookSource.removeGroup('搜索链接规则为空');

        try {
          // 1.3 执行搜索（对应原项目 Line 163）
          final searchBooks = await WebBook.searchBookAwait(
            bookSource,
            searchWord,
          );

          if (searchBooks.isEmpty) {
            // 1.4 搜索结果为空（对应原项目 Line 165）
            bookSource.addGroup('搜索失效');
            print('CheckSource._doCheckSource - 搜索失效');
          } else {
            // 1.5 搜索成功，继续校验详情、目录、正文（对应原项目 Line 167-169）
            bookSource.removeGroup('搜索失效');
            print(
              'CheckSource._doCheckSource - 搜索成功，找到 ${searchBooks.length} 本书',
            );

            // 1.6 校验第一本搜索结果（对应原项目 Line 168）
            final firstBook = searchBooks.first.toBook();
            await _checkBook(firstBook, bookSource, isSearchBook: true);
          }
        } catch (e) {
          print('CheckSource._doCheckSource - 搜索失败: $e');
          bookSource.addGroup('搜索失效');
        }
      } else {
        // 1.7 搜索 URL 为空（对应原项目 Line 171）
        bookSource.addGroup('搜索链接规则为空');
        print('CheckSource._doCheckSource - 搜索链接规则为空');
      }
    }

    // 2. 校验发现书籍（对应原项目 Line 174-191）
    if (checkDiscovery &&
        bookSource.exploreUrl != null &&
        bookSource.exploreUrl!.isNotEmpty) {
      print('CheckSource._doCheckSource - 开始校验发现功能');

      // 2.1 获取第一个非空的发现 URL（对应原项目 Line 176-178）
      final exploreKinds = bookSource.getExploreKinds();
      String? url;
      for (final kind in exploreKinds) {
        if (kind.url != null && kind.url!.isNotEmpty) {
          url = kind.url;
          break;
        }
      }

      if (url == null || url.isEmpty) {
        // 2.2 发现规则为空（对应原项目 Line 180）
        bookSource.addGroup('发现规则为空');
        print('CheckSource._doCheckSource - 发现规则为空');
      } else {
        bookSource.removeGroup('发现规则为空');

        try {
          // 2.3 执行发现（对应原项目 Line 183）
          final exploreBooks = await WebBook.exploreBookAwait(bookSource, url);

          if (exploreBooks.isEmpty) {
            // 2.4 发现结果为空（对应原项目 Line 185）
            bookSource.addGroup('发现失效');
            print('CheckSource._doCheckSource - 发现失效');
          } else {
            // 2.5 发现成功，继续校验详情、目录、正文（对应原项目 Line 187-189）
            bookSource.removeGroup('发现失效');
            print(
              'CheckSource._doCheckSource - 发现成功，找到 ${exploreBooks.length} 本书',
            );

            // 2.6 校验第一本发现结果（对应原项目 Line 188）
            final firstBook = exploreBooks.first.toBook();
            await _checkBook(firstBook, bookSource, isSearchBook: false);
          }
        } catch (e) {
          print('CheckSource._doCheckSource - 发现失败: $e');
          bookSource.addGroup('发现失效');
        }
      }
    }

    // 3. 检查是否有无效分组（对应原项目 Line 192-195）
    final finalCheckMessage = bookSource.getInvalidGroupNames();
    if (finalCheckMessage.isNotEmpty) {
      throw Exception(finalCheckMessage);
    }

    print('CheckSource._doCheckSource - 校验完成');
  }

  /// 校验书源的详情、目录、正文（对应原项目 CheckSourceService.checkBook Line 201-242）
  ///
  /// [book] 书籍实体
  /// [source] 书源实体
  /// [isSearchBook] 是否是搜索结果（true: 搜索, false: 发现）
  static Future<void> _checkBook(
    Book book,
    BookSource source, {
    bool isSearchBook = true,
  }) async {
    try {
      // 1. 如果不校验详情，直接返回（对应原项目 Line 203-205）
      if (!checkInfo) {
        print('CheckSource._checkBook - 跳过详情校验');
        return;
      }

      print('CheckSource._checkBook - 开始校验详情');

      // 2. 校验详情（对应原项目 Line 207-209）
      if (book.tocUrl.isEmpty) {
        await WebBook.getBookInfoAwait(source, book);
        print('CheckSource._checkBook - 详情校验完成');
      }

      // 3. 如果不校验分类或是文件类型，直接返回（对应原项目 Line 210-212）
      if (!checkCategory || source.bookSourceType == BookSourceType.file) {
        print('CheckSource._checkBook - 跳过目录校验');
        return;
      }

      print('CheckSource._checkBook - 开始校验目录');

      // 4. 校验目录（对应原项目 Line 214-218）
      final toc = await WebBook.getChapterListAwait(source, book);

      // 4.1 过滤卷章节并取前2个（对应原项目 Line 215-217）
      final filteredToc = toc
          .where(
            (chapter) =>
                !(chapter.isVolume && chapter.url.startsWith(chapter.title)),
          )
          .take(2)
          .toList();

      if (filteredToc.isEmpty) {
        throw Exception('目录为空');
      }

      final nextChapterUrl = filteredToc.length > 1
          ? filteredToc[1].url
          : filteredToc[0].url;
      print('CheckSource._checkBook - 目录校验完成，找到 ${filteredToc.length} 章');

      // 5. 如果不校验正文，直接返回（对应原项目 Line 219-221）
      if (!checkContent) {
        print('CheckSource._checkBook - 跳过正文校验');
        return;
      }

      print('CheckSource._checkBook - 开始校验正文');

      // 6. 校验正文（对应原项目 Line 223-229）
      await WebBook.getContentAwait(
        source,
        book,
        filteredToc[0],
        nextChapterUrl: nextChapterUrl,
        needSave: false,
      );

      print('CheckSource._checkBook - 正文校验完成');

      // 7. 校验成功，移除错误分组（对应原项目 Line 238-240）
      final bookType = isSearchBook ? '搜索' : '发现';
      source.removeGroup('$bookType目录失效');
      source.removeGroup('$bookType正文失效');
    } catch (e) {
      print('CheckSource._checkBook - 校验失败: $e');

      // 8. 校验失败，添加错误分组（对应原项目 Line 230-236）
      final bookType = isSearchBook ? '搜索' : '发现';

      if (e is Exception && e.toString().contains('正文')) {
        source.addGroup('$bookType正文失效');
      } else if (e is Exception && e.toString().contains('目录')) {
        source.addGroup('$bookType目录失效');
      } else {
        rethrow;
      }
    }
  }

  /// 停止书源校验服务
  static Future<void> stop() async {
    // 取消所有调试任务
    Debug.cancelDebug(destroy: true);
    Debug.finishChecking();
  }

  /// 恢复书源校验服务（对应原项目 CheckSourceService.resume Line 41-45）
  ///
  /// 注意：在原项目中，resume 只是更新通知显示
  /// 在 Flutter 中，由于没有后台服务，此方法暂不需要特殊逻辑
  static Future<void> resume() async {
    print('CheckSource.resume - 恢复书源校验');
    // 在 Flutter 中，校验任务在前台运行，无需特殊恢复逻辑
    // 如需实现完整的暂停/恢复功能，需要添加任务状态管理
  }
}
