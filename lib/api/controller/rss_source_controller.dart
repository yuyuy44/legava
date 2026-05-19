import '../../data/app_database.dart';
import '../../data/entities/rss_source.dart';
import '../../helpers/source/source_help.dart'; // SourceHelp
import '../../utils/json_utils.dart';
import '../return_data.dart';

/// RSS 源控制器（对应原项目 api/controller/RssSourceController.kt）
///
/// 提供 RSS 源管理相关的 API 接口：
/// - 获取所有 RSS 源
/// - 保存单个/批量 RSS 源
/// - 获取指定 RSS 源
/// - 删除 RSS 源
///
/// 原项目位置：io.legado.app.api.controller.RssSourceController (Line 1-78)
class RssSourceController {
  /// 获取所有 RSS 源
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
    final rssSources = await appDb.rssSourceDao.getAll();
    final returnData = ReturnData();

    if (rssSources.isEmpty) {
      return returnData.setErrorMsg('源列表为空');
    }

    return returnData.setData(rssSources);
  }

  /// 保存 RSS 源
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
      return returnData.setErrorMsg('数据不能为空');
    }

    try {
      final source = JsonUtils.fromJson<RssSource>(
        postData,
        RssSource.fromJson,
      );
      if (source == null) {
        return returnData.setErrorMsg('转换源失败');
      }

      if (source.sourceName.isEmpty || source.sourceUrl.isEmpty) {
        return returnData.setErrorMsg('源名称和URL不能为空');
      }

      await appDb.rssSourceDao.insertRssSource(rssSource: source);
      return returnData.setData('');
    } catch (e) {
      return returnData.setErrorMsg('转换源失败${e.toString()}');
    }
  }

  /// 批量保存 RSS 源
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
      return ReturnData().setErrorMsg('数据不能为空');
    }

    final okSources = <RssSource>[];
    final rssSources = JsonUtils.fromJsonList<RssSource>(
      postData,
      RssSource.fromJson,
    );

    if (rssSources == null || rssSources.isEmpty) {
      return ReturnData().setErrorMsg('转换源失败');
    }

    for (final rssSource in rssSources) {
      if (rssSource.sourceName.isEmpty || rssSource.sourceUrl.isEmpty) {
        continue;
      }
      await appDb.rssSourceDao.insertRssSource(rssSource: rssSource);
      okSources.add(rssSource);
    }

    return ReturnData().setData(okSources);
  }

  /// 获取指定 RSS 源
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
      return returnData.setErrorMsg('参数url不能为空，请指定书源地址');
    }

    final source = await appDb.rssSourceDao.getByKey(url);
    if (source == null) {
      return returnData.setErrorMsg('未找到源，请检查源地址');
    }

    return returnData.setData(source);
  }

  /// 删除 RSS 源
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
      return ReturnData().setErrorMsg('没有传递数据');
    }

    try {
      final rssSources = JsonUtils.fromJsonList<RssSource>(
        postData,
        RssSource.fromJson,
      );
      if (rssSources == null || rssSources.isEmpty) {
        return ReturnData().setErrorMsg('格式不对');
      }

      // 删除 RSS 源（对应原项目 Line 70: SourceHelp.deleteRssSources(rssSources)）
      await SourceHelp.deleteRssSources(rssSources);

      return ReturnData().setData('已执行');
    } catch (e) {
      return ReturnData().setErrorMsg('格式不对');
    }
  }
}
