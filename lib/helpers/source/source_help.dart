/// 源帮助类
///
/// 对应原项目: io.legado.app.help.source.SourceHelp.kt
///
/// 提供源管理、18+检测、排序调整等功能
library;

import 'package:flutter/services.dart';
import '../../data/app_database.dart'; // appDb
import '../../data/entities/book_source.dart';
import '../../data/entities/rss_source.dart';
import '../cache_manager.dart';
import '../config/source_config.dart';
import '../../utils/encoder_utils.dart';

/// 源帮助类
class SourceHelp {
  /// 18+ 网站黑名单（从 assets 加载）
  static Set<String>? _list18Plus;

  /// 加载 18+ 黑名单
  ///
  /// 对应原项目: private val list18Plus by lazy { ... }
  static Future<Set<String>> _load18PlusList() async {
    if (_list18Plus != null) return _list18Plus!;

    try {
      // 从 assets 加载 18PlusList.txt
      final data = await rootBundle.loadString('assets/18PlusList.txt');

      _list18Plus = data
          .split('\n')
          .where((s) => s.trim().isNotEmpty)
          .map((s) => EncoderUtils.base64Decode(s.trim()))
          .toSet();
    } catch (e) {
      // 加载失败，返回空集合
      _list18Plus = {};
    }

    return _list18Plus!;
  }

  /// 检测是否为 18+ 网站
  ///
  /// 对应原项目: private fun is18Plus(url: String?): Boolean
  ///
  /// [url] 网址
  static Future<bool> is18Plus(String? url) async {
    if (url == null) return false;

    final list = await _load18PlusList();
    if (list.isEmpty) return false;

    try {
      // 解析 URL
      final uri = Uri.parse(url);
      final host = uri.host;

      if (host.isEmpty) return false;

      // 提取域名主机部分（例如: www.example.com -> example.com）
      final parts = host.split('.');
      if (parts.length < 2) return false;

      final mainHost = '${parts[parts.length - 2]}.${parts.last}';
      return list.contains(mainHost);
    } catch (e) {
      return false;
    }
  }

  /// 插入书源（带 18+ 检测）
  ///
  /// 对应原项目: fun insertBookSource(vararg bookSources: BookSource)
  ///
  /// [sources] 书源列表
  /// [on18PlusDetected] 检测到 18+ 网站时的回调
  static Future<void> insertBookSources(
    List<BookSource> sources, {
    Function(String sourceName)? on18PlusDetected,
  }) async {
    // 分组：18+ 和非 18+
    final allowedSources = <BookSource>[];
    final blockedSources = <BookSource>[];

    for (final source in sources) {
      final isBlocked = await is18Plus(source.bookSourceUrl);
      if (isBlocked) {
        blockedSources.add(source);
      } else {
        allowedSources.add(source);
      }
    }

    // 处理 18+ 网站
    if (blockedSources.isNotEmpty && on18PlusDetected != null) {
      for (final source in blockedSources) {
        on18PlusDetected('${source.bookSourceName}是18+网址,禁止导入.');
      }
    }

    // 插入允许的书源
    if (allowedSources.isNotEmpty) {
      // 对应原项目: appDb.bookSourceDao.insert(*sources)
      await appDb.bookSourceDao.insertBookSource(bookSourcesList: allowedSources);

      // 异步调整排序序号
      adjustSortNumber();
    }
  }

  /// 插入 RSS 源（带 18+ 检测）
  ///
  /// 对应原项目: fun insertRssSource(vararg rssSources: RssSource)
  ///
  /// [sources] RSS 源列表
  /// [on18PlusDetected] 检测到 18+ 网站时的回调
  static Future<void> insertRssSources(
    List<RssSource> sources, {
    Function(String sourceName)? on18PlusDetected,
  }) async {
    // 分组：18+ 和非 18+
    final allowedSources = <RssSource>[];
    final blockedSources = <RssSource>[];

    for (final source in sources) {
      final isBlocked = await is18Plus(source.sourceUrl);
      if (isBlocked) {
        blockedSources.add(source);
      } else {
        allowedSources.add(source);
      }
    }

    // 处理 18+ 网站
    if (blockedSources.isNotEmpty && on18PlusDetected != null) {
      for (final source in blockedSources) {
        on18PlusDetected('${source.sourceName}是18+网址,禁止导入.');
      }
    }

    // 插入允许的 RSS 源
    if (allowedSources.isNotEmpty) {
      // 对应原项目: appDb.rssSourceDao.insert(*sources)
      await appDb.rssSourceDao.insertBatch(allowedSources);
    }
  }

  /// 删除书源
  ///
  /// 对应原项目: fun deleteBookSource(key: String)
  ///
  /// [key] 书源 URL
  static Future<void> deleteBookSource(String key) async {
    await _deleteBookSourceInternal(key);
    await AppCacheManager.clearSourceVariables();
  }

  /// 批量删除书源
  ///
  /// 对应原项目: fun deleteBookSources(sources: List< BookSource >)
  ///
  /// [sources] 书源列表
  static Future<void> deleteBookSources(List<BookSource> sources) async {
    for (final source in sources) {
      await _deleteBookSourceInternal(source.bookSourceUrl);
    }
    await AppCacheManager.clearSourceVariables();
  }

  /// 内部方法：删除书源
  static Future<void> _deleteBookSourceInternal(String key) async {
    // 删除书源（使用 deleteByUrl）
    await appDb.bookSourceDao.deleteBookSource(url: key);

    // 删除缓存变量
    await appDb.cacheDao.deleteSourceVariables(key);

    // 删除源配置
    SourceConfig.removeSource(key);
  }

  /// 删除 RSS 源
  ///
  /// 对应原项目: fun deleteRssSource(key: String)
  ///
  /// [key] RSS 源 URL
  static Future<void> deleteRssSource(String key) async {
    await _deleteRssSourceInternal(key);
    await AppCacheManager.clearSourceVariables();
  }

  /// 批量删除 RSS 源
  ///
  /// 对应原项目: fun deleteRssSources(sources: List< RssSource >)
  ///
  /// [sources] RSS 源列表
  static Future<void> deleteRssSources(List<RssSource> sources) async {
    for (final source in sources) {
      await _deleteRssSourceInternal(source.sourceUrl);
    }
    await AppCacheManager.clearSourceVariables();
  }

  /// 内部方法：删除 RSS 源
  static Future<void> _deleteRssSourceInternal(String key) async {
    // 删除 RSS 源（对应原项目: appDb.rssSourceDao.delete(key)）
    await appDb.rssSourceDao.deleteByUrl(key);

    // 删除 RSS 文章（对应原项目: appDb.rssArticleDao.delete(origin)）
    await appDb.rssArticleDao.deleteByOrigin(key);

    // 删除缓存变量
    await appDb.cacheDao.deleteSourceVariables(key);
  }

  /// 启用/禁用源
  ///
  /// 对应原项目: fun enableSource(key: String, type: Int, enable: Boolean)
  ///
  /// [key] 源 URL
  /// [isBookSource] 是否为书源（true=书源，false=RSS源）
  /// [enable] 是否启用
  static Future<void> enableSource(
    String key, {
    required bool isBookSource,
    required bool enable,
  }) async {
    if (isBookSource) {
      await appDb.bookSourceDao.enableBookSource(bookSourceUrl: key, enable: enable);
    } else {
      // TODO: RssSourceDao 需要实现 enableRssSource 方法
      // await appDb.rssSourceDao.enableRssSource(rssSourceUrl: key, enable: enable);
      print('⚠️ RSS 源启用功能待实现');
    }
  }

  /// 调整排序序号
  ///
  /// 对应原项目: fun adjustSortNumber()
  ///
  /// 当排序序号超出范围或有重复时，重新调整
  static Future<void> adjustSortNumber() async {
    try {
      // 获取排序信息（getter 属性）
      final maxOrder = await appDb.bookSourceDao.getMaxOrder();
      final minOrder = await appDb.bookSourceDao.getMinOrder();
      final hasDuplicate = await appDb.bookSourceDao.hasDuplicateOrder();

      // 检查是否需要调整
      if (maxOrder > 99999 || minOrder < -99999 || hasDuplicate) {
        // 获取所有书源（对应原项目: appDb.bookSourceDao.all）
        final sources = await appDb.bookSourceDao.getAll();

        // 重新分配排序序号（对应原项目: bookSource.customOrder = index）
        for (var i = 0; i < sources.length; i++) {
          sources[i].customOrder = i;
        }

        // 批量更新排序（对应原项目: appDb.bookSourceDao.upOrder(sources)）
        await appDb.bookSourceDao.upOrderBookSource(bookSourcesList: sources);
      }
    } catch (e) {
      // 调整失败，静默处理
      print('Failed to adjust sort number: $e');
    }
  }

  /// 删除书源（根据类型）
  ///
  /// 对应原项目: fun deleteSource(key: String, @SourceType.Type type: Int)
  ///
  /// [key] 书源键
  /// [type] 书源类型（0=book, 1=rss）
  static Future<void> deleteSource(String key, int type) async {
    if (type == 0) {
      // 书源
      await deleteBookSource(key);
    } else {
      // RSS 源
      await deleteRssSource(key);
    }
  }

  /// 获取书源（根据类型）
  ///
  /// 对应原项目: fun getSource(key: String?, @SourceType.Type type: Int): BaseSource?
  ///
  /// [key] 书源键
  /// [type] 书源类型（0=book, 1=rss）
  static Future<dynamic> getSource(String? key, int type) async {
    if (key == null) return null;

    switch (type) {
      case 0: // SourceType.book
        return await appDb.bookSourceDao.getBookSource(key);
      case 1: // SourceType.rss
        return await appDb.rssSourceDao.getByKey(key);
      default:
        return null;
    }
  }
}

/// 应用缓存管理器
class AppCacheManager {
  /// 清除源变量缓存
  ///
  /// 对应原项目: AppCacheManager.clearSourceVariables()
  static Future<void> clearSourceVariables() async {
    // 调用全局函数
    appCacheClearSourceVariables();
  }
}
