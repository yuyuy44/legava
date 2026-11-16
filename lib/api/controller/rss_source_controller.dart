import 'package:legava/generated/i18n_keys.dart';
import '../../data/app_database.dart';
import '../../data/entities/rss_source.dart';
import '../../helpers/source/source_help.dart'; // SourceHelp
import '../../utils/app_i18n.dart';
import '../../utils/json_utils.dart';
import '../return_data.dart';

/// 订阅源控制器（对应原项目 api/controller/RssSourceController.kt）
///
/// 提供 订阅源管理相关的 API 接口：
/// - 获取所有 订阅源
/// - 保存单个/批量 订阅源
/// - 获取指定 订阅源
/// - 删除 订阅源
///
/// 原项目位置：io.legado.app.api.controller.RssSourceController (Line 1-78)
class RssSourceController {
  /// 获取所有 订阅源
  ///
  /// 对应原项目 Line 15-22:
  /// ```kotlin
  /// val sources: ReturnData
  ///     get() {
  ///         val source = appDb.rssSourceDao.all
  ///         return if (source.isEmpty()) {
  ///             returnData.setErrorMsg("源列表为空")
  ///         } else returnData.setData(source)
  ///     }
  /// ```
  static Future<ReturnData> get sources async {
    final rssSources = await appDb.rssSourceDao.all;
    final returnData = ReturnData();

    if (rssSources.isEmpty) {
      return returnData.setErrorMsg(AppI18n.t('source_list_empty'));
    }

    return returnData.setData(rssSources);
  }

  /// 保存 订阅源
  ///
  /// 对应原项目 Line 24-38:
  /// ```kotlin
  /// fun saveSource(postData: String?): ReturnData {
  ///     GSON.fromJsonObject<RssSource>(postData).onFailure {
  ///         returnData.setErrorMsg("转换源失败${it.localizedMessage}")
  ///     }.onSuccess { source ->
  ///         if (TextUtils.isEmpty(source.sourceName) || TextUtils.isEmpty(source.sourceUrl)) {
  ///             returnData.setErrorMsg("源名称和URL不能为空")
  ///         } else {
  ///             appDb.rssSourceDao.insert(source)
  ///             returnData.setData("")
  ///         }
  ///     }
  ///     return returnData
  /// }
  /// ```
  static Future<ReturnData> saveSource(String? postData) async {
    final returnData = ReturnData();

    if (postData == null || postData.isEmpty) {
      return returnData.setErrorMsg(AppI18n.t('data_can_not_be_empty'));
    }

    try {
      final source = JsonUtils.fromJson<RssSource>(
        postData,
        RssSource.fromJson,
      );
      if (source == null) {
        return returnData.setErrorMsg(AppI18n.t('convert_source_failed'));
      }

      if (source.sourceName.isEmpty || source.sourceUrl.isEmpty) {
        return returnData.setErrorMsg(AppI18n.t('source_name_url_empty'));
      }

      await appDb.rssSourceDao.insertRssSource(rssSource: source);
      return returnData.setData('');
    } catch (e) {
      return returnData.setErrorMsg(I18nFmt.convertSourceFailedArg(e));
    }
  }

  /// 批量保存 订阅源
  ///
  /// 对应原项目 Line 40-55:
  /// ```kotlin
  /// fun saveSources(postData: String?): ReturnData {
  ///     val source = GSON.fromJsonArray<RssSource>(postData).getOrNull()
  ///     if (source.isNullOrEmpty()) {
  ///         return ReturnData().setErrorMsg("转换源失败")
  ///     }
  ///     for (rssSource in source) {
  ///         if (rssSource.sourceName.isBlank() || rssSource.sourceUrl.isBlank()) {
  ///             continue
  ///         }
  ///         appDb.rssSourceDao.insert(rssSource)
  ///         okSources.add(rssSource)
  ///     }
  ///     return ReturnData().setData(okSources)
  /// }
  /// ```
  static Future<ReturnData> saveSources(String? postData) async {
    if (postData == null || postData.isEmpty) {
      return ReturnData().setErrorMsg(AppI18n.t('data_can_not_be_empty'));
    }

    final okSources = <RssSource>[];
    final rssSources = JsonUtils.fromJsonList<RssSource>(
      postData,
      RssSource.fromJson,
    );

    if (rssSources == null || rssSources.isEmpty) {
      return ReturnData().setErrorMsg(AppI18n.t('convert_source_failed'));
    }

    // 先过滤出有效源，再批量插入（避免循环顺序 await 造成 N 次事务开销）
    // 对齐原项目语义：原项目在 Room 后台线程逐条 insert（Room 默认每条独立事务），
    // Flutter drift 批量插入在单事务中完成，性能更优且结果一致。
    for (final rssSource in rssSources) {
      if (rssSource.sourceName.isEmpty || rssSource.sourceUrl.isEmpty) {
        continue;
      }
      okSources.add(rssSource);
    }
    if (okSources.isNotEmpty) {
      await appDb.rssSourceDao.insertRssSource(rssSourcesList: okSources);
    }

    return ReturnData().setData(okSources);
  }

  /// 获取指定 订阅源
  ///
  /// 对应原项目 Line 57-66:
  /// ```kotlin
  /// fun getSource(parameters: Map<String, List<String>>): ReturnData {
  ///     val url = parameters["url"]?.firstOrNull()
  ///     val source = appDb.rssSourceDao.getByKey(url)
  ///         ?: return returnData.setErrorMsg("未找到源，请检查源地址")
  ///     return returnData.setData(source)
  /// }
  /// ```
  static Future<ReturnData> getSource(
    Map<String, List<String>> parameters,
  ) async {
    final url = parameters['url']?.firstOrNull;
    final returnData = ReturnData();

    if (url == null || url.isEmpty) {
      return returnData.setErrorMsg(AppI18n.t('param_url_empty_rss'));
    }

    final source = await appDb.rssSourceDao.getByKey(url);
    if (source == null) {
      return returnData.setErrorMsg(AppI18n.t('source_not_found_check_rss'));
    }

    return returnData.setData(source);
  }

  /// 删除 订阅源
  ///
  /// 对应原项目 Line 68-76:
  /// ```kotlin
  /// fun deleteSources(postData: String?): ReturnData {
  ///     postData ?: return ReturnData().setErrorMsg("没有传递数据")
  ///     GSON.fromJsonArray<RssSource>(postData).onFailure {
  ///         return ReturnData().setErrorMsg("格式不对")
  ///     }.onSuccess {
  ///         SourceHelp.deleteRssSources(it)
  ///     }
  ///     return ReturnData().setData("已执行")
  /// }
  /// ```
  static Future<ReturnData> deleteSources(String? postData) async {
    if (postData == null || postData.isEmpty) {
      return ReturnData().setErrorMsg(AppI18n.t('no_data_transferred'));
    }

    try {
      final rssSources = JsonUtils.fromJsonList<RssSource>(
        postData,
        RssSource.fromJson,
      );
      if (rssSources == null || rssSources.isEmpty) {
        return ReturnData().setErrorMsg(AppI18n.t('wrong_format'));
      }

      // 删除 订阅源（对应原项目 Line 70: SourceHelp.deleteRssSources(rssSources)）
      await SourceHelp.deleteRssSources(rssSources);

      return ReturnData().setData(AppI18n.t('executed'));
    } catch (e) {
      return ReturnData().setErrorMsg(AppI18n.t('wrong_format'));
    }
  }
}
