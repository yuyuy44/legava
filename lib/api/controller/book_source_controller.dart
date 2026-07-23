import '../../data/app_database.dart';
import '../../data/entities/book_source.dart';
import '../../helpers/source/source_help.dart'; // SourceHelp
import '../../utils/app_i18n.dart';
import '../../utils/json_utils.dart';
import '../return_data.dart';

/// 书源控制器（对应原项目 api/controller/BookSourceController.kt）
///
/// 提供书源管理相关的 API 接口：
/// - 获取所有书源
/// - 保存单个/批量书源
/// - 获取指定书源
/// - 删除书源
///
/// 原项目位置：io.legado.app.api.controller.BookSourceController (Line 1-81)
class BookSourceController {
  /// 获取所有书源
  ///
  /// 对应原项目 Line 15-22:
  /// ```kotlin
  /// val sources: ReturnData
  ///     get() {
  ///         val bookSources = appDb.bookSourceDao.all
  ///         return if (bookSources.isEmpty()) {
  ///             returnData.setErrorMsg("设备源列表为空")
  ///         } else returnData.setData(bookSources)
  ///     }
  /// ```
  static Future<ReturnData> get sources async {
    final bookSources = await appDb.bookSourceDao.all;
    final returnData = ReturnData();

    if (bookSources.isEmpty) {
      return returnData.setErrorMsg(AppI18n.t('device_source_list_empty'));
    }

    return returnData.setData(bookSources);
  }

  /// 保存书源
  ///
  /// 对应原项目 Line 24-39:
  /// ```kotlin
  /// fun saveSource(postData: String?): ReturnData {
  ///     val bookSource = GSON.fromJsonObject<BookSource>(postData).getOrNull()
  ///     if (bookSource != null) {
  ///         if (TextUtils.isEmpty(bookSource.bookSourceName) || TextUtils.isEmpty(bookSource.bookSourceUrl)) {
  ///             returnData.setErrorMsg("源名称和URL不能为空")
  ///         } else {
  ///             appDb.bookSourceDao.insert(bookSource)
  ///             returnData.setData("")
  ///         }
  ///     } else {
  ///         returnData.setErrorMsg("转换源失败")
  ///     }
  ///     return returnData
  /// }
  /// ```
  static Future<ReturnData> saveSource(String? postData) async {
    final returnData = ReturnData();

    if (postData == null || postData.isEmpty) {
      return returnData.setErrorMsg(AppI18n.t('data_can_not_be_empty'));
    }

    final bookSource = JsonUtils.fromJson<BookSource>(
      postData,
      BookSource.fromJson,
    );

    if (bookSource == null) {
      return returnData.setErrorMsg(AppI18n.t('convert_source_failed'));
    }

    if (bookSource.bookSourceName.isEmpty || bookSource.bookSourceUrl.isEmpty) {
      return returnData.setErrorMsg(AppI18n.t('source_name_url_empty'));
    }

    await appDb.bookSourceDao.insertBookSource(bookSource: bookSource);
    return returnData.setData('');
  }

  /// 批量保存书源
  ///
  /// 对应原项目 Line 41-57:
  /// ```kotlin
  /// fun saveSources(postData: String?): ReturnData {
  ///     val bookSources = GSON.fromJsonArray<BookSource>(postData).getOrNull()
  ///     if (bookSources.isNullOrEmpty()) {
  ///         return ReturnData().setErrorMsg("转换源失败")
  ///     }
  ///     bookSources.forEach { bookSource ->
  ///         if (bookSource.bookSourceName.isNotBlank() && bookSource.bookSourceUrl.isNotBlank()) {
  ///             appDb.bookSourceDao.insert(bookSource)
  ///             okSources.add(bookSource)
  ///         }
  ///     }
  ///     return ReturnData().setData(okSources)
  /// }
  /// ```
  static Future<ReturnData> saveSources(String? postData) async {
    if (postData == null || postData.isEmpty) {
      return ReturnData().setErrorMsg(AppI18n.t('data_empty'));
    }

    final okSources = <BookSource>[];
    final bookSources = JsonUtils.fromJsonList<BookSource>(
      postData,
      BookSource.fromJson,
    );

    if (bookSources == null || bookSources.isEmpty) {
      return ReturnData().setErrorMsg(AppI18n.t('convert_source_failed'));
    }

    // 先过滤出有效源，再批量插入（避免循环顺序 await 造成 N 次事务开销）
    // 对齐原项目语义：原项目在 Room 后台线程 forEach insert（Room 默认每条独立事务），
    // Flutter drift 批量插入在单事务中完成，性能更优且结果一致。
    for (final bookSource in bookSources) {
      if (bookSource.bookSourceName.isNotEmpty &&
          bookSource.bookSourceUrl.isNotEmpty) {
        okSources.add(bookSource);
      }
    }
    if (okSources.isNotEmpty) {
      await appDb.bookSourceDao.insertBookSource(bookSourcesList: okSources);
    }

    return ReturnData().setData(okSources);
  }

  /// 获取指定书源
  ///
  /// 对应原项目 Line 59-68:
  /// ```kotlin
  /// fun getSource(parameters: Map<String, List<String>>): ReturnData {
  ///     val url = parameters["url"]?.firstOrNull()
  ///     val bookSource = appDb.bookSourceDao.getBookSource(url)
  ///         ?: return returnData.setErrorMsg("未找到源，请检查书源地址")
  ///     return returnData.setData(bookSource)
  /// }
  /// ```
  static Future<ReturnData> getSource(
    Map<String, List<String>> parameters,
  ) async {
    final url = parameters['url']?.firstOrNull;
    final returnData = ReturnData();

    if (url == null || url.isEmpty) {
      return returnData.setErrorMsg(AppI18n.t('param_url_empty_source'));
    }

    final bookSource = await appDb.bookSourceDao.getBookSource(url);
    if (bookSource == null) {
      return returnData.setErrorMsg(AppI18n.t('source_not_found_check_book'));
    }

    return returnData.setData(bookSource);
  }

  /// 删除书源
  ///
  /// 对应原项目 Line 70-79:
  /// ```kotlin
  /// fun deleteSources(postData: String?): ReturnData {
  ///     kotlin.runCatching {
  ///         GSON.fromJsonArray<BookSource>(postData).getOrThrow().let {
  ///             SourceHelp.deleteBookSources(it)
  ///         }
  ///     }.onFailure {
  ///         return ReturnData().setErrorMsg(it.localizedMessage ?: "数据格式错误")
  ///     }
  ///     return ReturnData().setData("已执行")
  /// }
  /// ```
  static Future<ReturnData> deleteSources(String? postData) async {
    try {
      final bookSources = JsonUtils.fromJsonList<BookSource>(
        postData,
        BookSource.fromJson,
      );
      if (bookSources == null || bookSources.isEmpty) {
        return ReturnData().setErrorMsg(AppI18n.t('data_format_error'));
      }

      // 删除书源（对应原项目 Line 73: SourceHelp.deleteBookSources(bookSources)）
      await SourceHelp.deleteBookSources(bookSources);

      return ReturnData().setData(AppI18n.t('executed'));
    } catch (e) {
      return ReturnData().setErrorMsg(e.toString());
    }
  }
}
