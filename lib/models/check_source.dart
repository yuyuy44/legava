/// 书源校验配置类 - 100% 对齐原 Android 项目的 CheckSource.kt
///
/// 管理书源校验的配置项，包括：
/// - 校验关键词
/// - 超时时间
/// - 校验项目（搜索、发现、详情、分类、正文）
/// - 配置的保存和加载
///
/// 注意：校验执行逻辑统一通过 CheckSourceService，此类只负责配置管理
library;

import '../data/entities/cache.dart';
import '../data/app_database.dart'; // appDb
import '../utils/app_i18n.dart'; // AppI18n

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
      checkItem = '$checkItem ${AppI18n.t('search')}';
    }

    if (checkDiscovery) {
      checkItem = '$checkItem ${AppI18n.t('discovery')}';
    }

    if (checkInfo) {
      checkItem = '$checkItem ${AppI18n.t('source_tab_info')}';
    }

    if (checkCategory) {
      checkItem = '$checkItem ${AppI18n.t('chapter_list')}';
    }

    if (checkContent) {
      checkItem = '$checkItem ${AppI18n.t('main_body')}';
    }

    final timeoutSeconds = (timeout / 1000).toString();

    return AppI18n.tFormat('check_source_config_summary', [timeoutSeconds, checkItem]);
  }
}
