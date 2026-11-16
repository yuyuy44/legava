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

import 'package:legava/generated/i18n_keys.dart';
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
  /// 是否检查源地址（域名）可达性
  ///
  /// 对应原项目 `CheckSource.checkDomain`：**默认关闭**
  ///（`CacheManager.get("checkDomain")?.toBoolean() ?: false`）。
  /// 开启后会先用 TCP 连接探测域名，不通则直接判「域名失效」。
  /// 默认关闭是有道理的：部分站点对非常规探测敏感，误判代价高于收益。
  static bool checkDomain = false;

  /// 是否把校验错误写进书源注释（`// Error: ...`）
  ///
  /// 对应原项目 `CheckSource.wSourceComment`，**默认开启**
  ///（`CacheManager.get("wSourceComment")?.toBoolean() ?: true`）。
  /// 关闭后不再读写书源注释，避免改动用户的源定义。
  static bool wSourceComment = true;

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

    // 源地址检查（对应原项目 CacheManager.get("checkDomain") ?: false）
    final domainCache = await cacheDao.get('checkDomain');
    if (domainCache != null && domainCache.value.value != null) {
      checkDomain = domainCache.value.value!.toLowerCase() == 'true';
    }

    // 是否写入错误注释（对应原项目 wSourceComment，默认 true）
    final commentCache = await cacheDao.get('wSourceComment');
    if (commentCache != null && commentCache.value.value != null) {
      wSourceComment = commentCache.value.value!.toLowerCase() == 'true';
    }
  }

  /// 保存配置到缓存
  static Future<void> putConfig() async {
    final cacheDao = appDb.cacheDao;

    // 一次性批量写入：此前是 6 次独立的 insert + 各自一个事务，
    // 合并后只有 1 次事务往返。
    await cacheDao.insert(
      cachesList: [
        Cache(
          key: 'checkSourceTimeout',
          value: timeout.toString(),
        ).toCompanion(),
        Cache(key: 'checkSearch', value: checkSearch.toString()).toCompanion(),
        Cache(
          key: 'checkDiscovery',
          value: checkDiscovery.toString(),
        ).toCompanion(),
        Cache(key: 'checkInfo', value: checkInfo.toString()).toCompanion(),
        Cache(
          key: 'checkCategory',
          value: checkCategory.toString(),
        ).toCompanion(),
        Cache(
          key: 'checkContent',
          value: checkContent.toString(),
        ).toCompanion(),
        Cache(key: 'checkDomain', value: checkDomain.toString()).toCompanion(),
        Cache(
          key: 'wSourceComment',
          value: wSourceComment.toString(),
        ).toCompanion(),
        ],
        );
        }

  /// 获取配置摘要
  static String get summary {
    return _upSummary();
  }

  /// 更新摘要信息
  static String _upSummary() {
    var checkItem = '';

    // 与 doCheckSource 的检查顺序一致：域名在最前
    if (checkDomain) {
      checkItem = '$checkItem ${AppI18n.t('check_domain')}';
    }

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

    return I18nFmt.checkSourceConfigSummary(timeoutSeconds,
      checkItem,);
  }
}
