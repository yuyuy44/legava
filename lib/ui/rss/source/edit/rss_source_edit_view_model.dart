/// 订阅源编辑 ViewModel - 对应原项目的 RssSourceEditViewModel.kt
library;

import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:legava/helpers/http/unified_http.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/rss_source.dart';
import 'package:legava/helpers/cache_manager.dart';
import 'package:legava/helpers/http/cookie_store.dart';
import 'package:legava/helpers/rule_complete.dart';
import 'package:legava/helpers/source/rss_source_extensions.dart';
import 'package:legava/models/shared_js_scope.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/utils/string_extensions.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'rss_source_edit_view_model.g.dart';

/// 订阅源编辑状态
class RssSourceEditState {
  final RssSource? rssSource;
  final bool autoComplete;
  final String? error;

  const RssSourceEditState({
    this.rssSource,
    this.autoComplete = false,
    this.error,
  });

  RssSourceEditState copyWith({
    RssSource? rssSource,
    bool? autoComplete,
    String? error,
  }) {
    return RssSourceEditState(
      rssSource: rssSource ?? this.rssSource,
      autoComplete: autoComplete ?? this.autoComplete,
      error: error,
    );
  }
}

/// 订阅源编辑 ViewModel
///
/// 改为 family：以 sourceUrl 为 key，每个源一份独立实例与 state，
/// 编辑 B 源不会先渲染出 A 源的字段。autoDispose 使页面关闭即释放。
@Riverpod()
class RssSourceEditViewModel extends _$RssSourceEditViewModel {
  /// family 参数：被编辑的订阅源地址
  late final String? _sourceUrl;

  /// 数据库（经 provider 获取，测试可 override）
  /// 见 [appDatabaseProvider]——暴露的仍是同一个 appDb 单例，行为不变。
  AppDb get _appDb => ref.read(appDatabaseProvider);
  @override
  RssSourceEditState build(String? sourceUrl) {
    _sourceUrl = sourceUrl;
    return const RssSourceEditState();
  }

  /// 初始化数据（对应原项目 Line 28-39）
  Future<void> initData() async {
    final sourceUrl = _sourceUrl;

    // 无需手动重置：改为 family 后本实例就是这个 sourceUrl 专属的，
    // build() 返回的已是初始状态。
    try {
      if (sourceUrl != null && sourceUrl.isNotEmpty) {
        final source = await _appDb.rssSourceDao.getByKey(sourceUrl);
        state = state.copyWith(rssSource: source);
      } else {
        // 新建模式
        state = state.copyWith(rssSource: RssSource());
      }
    } catch (e) {
      state = state.copyWith(error: AppI18n.tFormat('load_failed_arg', [e]));
    }
  }

  /// 保存源（对应原项目 Line 41-75）
  Future<bool> save(RssSource source) async {
    try {
      // 验证必填字段（对应原项目 Line 43-45）
      if (source.sourceUrl.isEmpty || source.sourceName.isEmpty) {
        state = state.copyWith(error: AppI18n.t('source_name_url_empty'));
        return false;
      }

      final oldSource = state.rssSource ?? RssSource();

      // 如果源有变化，更新时间戳（对应原项目 Line 47-54）
      if (!_sourcesEqual(source, oldSource)) {
        source.lastUpdateTime = DateTime.now().millisecondsSinceEpoch;

        // 如果 sortUrl 变化，清除缓存（对应原项目 Line 49-51）
        if (oldSource.sortUrl != source.sortUrl) {
          await RssSourceExtensions.removeSortCache(oldSource);
        }

        // 如果 jsLib 变化，清除 JS 作用域（对应原项目 Line 52-54）
        if (oldSource.jsLib != source.jsLib) {
          await SharedJsScope.remove(oldSource.jsLib);
        }
      }

      // 删除旧源（对应原项目 Line 56-65）
      final existingSource = state.rssSource;
      if (existingSource != null && existingSource.sourceUrl.isNotEmpty) {
        await _appDb.rssSourceDao.deleteRssSource(rssSource: existingSource);

        // 如果 URL 变化，更新相关数据（对应原项目 Line 58-64）
        if (existingSource.sourceUrl != source.sourceUrl) {
          // 更新收藏的源地址
          await _appDb.rssStarDao.updateOrigin(
            source.sourceUrl,
            existingSource.sourceUrl,
          );
          // 更新文章的源地址
          await _appDb.rssArticleDao.updateOrigin(
            source.sourceUrl,
            existingSource.sourceUrl,
          );
          // 删除源变量缓存
          await _appDb.cacheDao.deleteSourceVariables(existingSource.sourceUrl);
          // 清除内存中的源变量缓存
          appCacheClearSourceVariables();
        }
      }

      // 插入新源（对应原项目 Line 66-67）
      await _appDb.rssSourceDao.insertRssSource(rssSource: source);
      state = state.copyWith(rssSource: source);
      return true;
    } catch (e) {
      state = state.copyWith(error: AppI18n.tFormat('save_failed_arg', [e]));
      return false;
    }
  }

  /// 从剪贴板粘贴源（对应原项目 Line 77-93）
  ///
  /// 支持 JSON 对象和 JSON 数组格式
  Future<void> pasteSource() async {
    try {
      final clipboardData = await Clipboard.getData(Clipboard.kTextPlain);
      final json = clipboardData?.text?.trim();

      if (json == null || json.isEmpty) {
        state = state.copyWith(error: AppI18n.t('clipboard_empty'));
        return;
      }

      final source = await _parseSource(json);
      if (source != null) {
        state = state.copyWith(rssSource: source);
      } else {
        state = state.copyWith(error: AppI18n.t('wrong_format'));
      }
    } catch (e) {
      state = state.copyWith(error: AppI18n.tFormat('wrong_format_arg', [e]));
    }
  }

  /// 导入源（对应原项目 Line 95-105）
  ///
  /// 支持：
  /// - URL 导入：下载远程内容再解析
  /// - JSON 数组：取第一个元素解析
  /// - JSON 对象：直接解析
  /// - 旧格式兼容：检测旧字段名转换
  Future<void> importSource(String text) async {
    try {
      final source = await _parseSource(text.trim());
      if (source != null) {
        state = state.copyWith(rssSource: source);
      } else {
        state = state.copyWith(error: AppI18n.t('wrong_format'));
      }
    } catch (e) {
      state = state.copyWith(error: AppI18n.tFormat('import_failed_arg', [e]));
    }
  }

  /// 解析源文本（对应原项目 BookSourceEditViewModel.importSource 的完整逻辑）
  ///
  /// 支持三种输入格式：
  /// 1. URL：下载远程内容后递归解析
  /// 2. JSON 数组：取第一个元素解析
  /// 3. JSON 对象：直接解析（含旧格式兼容）
  Future<RssSource?> _parseSource(String text) async {
    if (text.isEmpty) return null;

    // 1. URL 导入：下载远程内容再解析（对应原项目 text.isAbsUrl() 分支）
    if (text.isAbsUrl()) {
      try {
        final response = await UnifiedHttp().get(text);
        final body = response.body;
        if (body != null && body.isNotEmpty) {
          return await _parseSource(body.trim());
        }
      } catch (e) {
        throw Exception('下载远程源失败: $e');
      }
      return null;
    }

    // 2. JSON 数组：取第一个元素解析（对应原项目 text.isJsonArray() 分支）
    if (text.isJsonArray()) {
      try {
        final list = jsonDecode(text) as List<dynamic>;
        if (list.isNotEmpty) {
          final firstItem = list[0] as Map<String, dynamic>;
          return RssSource.fromJson(_convertOldFormat(firstItem));
        }
      } catch (e) {
        throw Exception('JSON数组解析失败: $e');
      }
      return null;
    }

    // 3. JSON 对象：直接解析（对应原项目 text.isJsonObject() 分支）
    if (text.isJsonObject()) {
      try {
        final jsonMap = jsonDecode(text) as Map<String, dynamic>;
        return RssSource.fromJson(_convertOldFormat(jsonMap));
      } catch (e) {
        throw Exception('JSON对象解析失败: $e');
      }
    }

    return null;
  }

  /// 旧格式兼容：检测旧字段名（camelCase）并转换为 snake_case
  ///
  /// 对应原项目 BookSourceEditViewModel 中对旧格式的检测逻辑
  /// （原项目使用 ImportOldData.fromOldBookSource 处理旧书源格式）
  ///
  /// RssSource 的 JSON 键使用 snake_case（如 source_url），
  /// 旧格式可能使用 camelCase（如 sourceUrl），需要转换
  Map<String, dynamic> _convertOldFormat(Map<String, dynamic> json) {
    // 旧格式 camelCase → 新格式 snake_case 映射
    const fieldMapping = <String, String>{
      'sourceUrl': 'source_url',
      'sourceName': 'source_name',
      'sourceIcon': 'source_icon',
      'sourceGroup': 'source_group',
      'sourceComment': 'source_comment',
      'variableComment': 'variable_comment',
      'jsLib': 'js_lib',
      'enabledCookieJar': 'enabled_cookie_jar',
      'concurrentRate': 'concurrent_rate',
      'loginUrl': 'login_url',
      'loginUi': 'login_ui',
      'loginCheckJs': 'login_check_js',
      'coverDecodeJs': 'cover_decode_js',
      'sortUrl': 'sort_url',
      'singleUrl': 'single_url',
      'articleStyle': 'article_style',
      'ruleArticles': 'rule_articles',
      'ruleNextPage': 'rule_next_page',
      'ruleTitle': 'rule_title',
      'rulePubDate': 'rule_pub_date',
      'ruleDescription': 'rule_description',
      'ruleImage': 'rule_image',
      'ruleLink': 'rule_link',
      'ruleContent': 'rule_content',
      'contentWhitelist': 'content_whitelist',
      'contentBlacklist': 'content_blacklist',
      'shouldOverrideUrlLoading': 'should_override_url_loading',
      'enableJs': 'enable_js',
      'loadWithBaseUrl': 'load_with_base_url',
      'injectJs': 'inject_js',
      'lastUpdateTime': 'last_update_time',
      'customOrder': 'custom_order',
      // v83 → v84 新增字段
      'startStyle': 'start_style',
      'startHtml': 'start_html',
      'startJs': 'start_js',
      'preloadJs': 'preload_js',
      'searchUrl': 'search_url',
      'nextContentUrl': 'next_content_url',
      'cacheFirst': 'cache_first',
    };

    final converted = <String, dynamic>{};
    for (final entry in json.entries) {
      final newKey = fieldMapping[entry.key] ?? entry.key;
      converted[newKey] = entry.value;
    }
    return converted;
  }

  /// 清除 Cookie（对应原项目 Line 106-110）
  Future<void> clearCookie(String sourceUrl) async {
    try {
      // 清除指定 URL 的 Cookie（对应原项目 CookieStore.removeCookie）
      cookieStore.removeCookie(sourceUrl);
      state = state.copyWith();
    } catch (e) {
      state = state.copyWith(
        error: AppI18n.tFormat('clear_cookie_failed_arg', [e]),
      );
    }
  }

  /// 切换自动补全（对应原项目 Line 148）
  void toggleAutoComplete() {
    state = state.copyWith(autoComplete: !state.autoComplete);
  }

  /// 规则自动补全（对应原项目 RssSourceEditViewModel.ruleComplete Line 112-117）
  ///
  /// [rule] 需要补全的规则
  /// [preRule] 预处理规则或列表规则
  /// [type] 补全结果的类型：1-文字(默认), 2-链接, 3-图片
  String? ruleComplete(String? rule, [String? preRule, int type = 1]) {
    if (state.autoComplete) {
      return RuleComplete.autoComplete(rule, preRule: preRule, type: type);
    }
    return rule;
  }

  /// 比较两个源是否相等
  bool _sourcesEqual(RssSource a, RssSource b) {
    return a.sourceUrl == b.sourceUrl &&
        a.sourceName == b.sourceName &&
        a.sourceIcon == b.sourceIcon &&
        a.sourceGroup == b.sourceGroup &&
        a.sourceComment == b.sourceComment &&
        a.sortUrl == b.sortUrl &&
        a.loginUrl == b.loginUrl &&
        a.header == b.header &&
        a.enabled == b.enabled &&
        a.singleUrl == b.singleUrl;
  }
}
