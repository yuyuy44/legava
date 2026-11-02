import 'dart:convert';
import 'package:json_annotation/json_annotation.dart';
import '../../helpers/js_extensions.dart'; // JsExtensions
import '../../utils/json_utils.dart'; // JsonUtils
import '../../constants/app_pattern.dart'; // AppPattern.splitGroupRegex
import '../../utils/java_hash_set.dart'; // javaHashSetOrder（对齐 toHashSet 顺序）
import '../../utils/string_extensions.dart'; // splitNotBlankByRegex
import 'base_source.dart'; // BaseSource

part 'rss_source.g.dart';

/// 订阅源实体类 - 对应原 Android 项目的 RssSource.kt
///
/// **原项目架构**: RssSource implements BaseSource (interface extends JsExtensions)
/// **Flutter 实现**: RssSource with JsExtensions, BaseSource (mixin 组合,模拟多重继承)
///
/// 用于管理RSS订阅源配置
@JsonSerializable()
class RssSource with JsExtensions, BaseSource {
  // 主键：源URL
  @JsonKey(name: 'source_url', defaultValue: '')
  String sourceUrl;

  // 名称
  @JsonKey(name: 'source_name', defaultValue: '')
  String sourceName;

  // 图标
  @JsonKey(name: 'source_icon', defaultValue: '')
  String sourceIcon;

  // 分组
  @JsonKey(name: 'source_group')
  String? sourceGroup;

  // 注释
  @JsonKey(name: 'source_comment')
  String? sourceComment;

  // 是否启用
  @JsonKey(name: 'enabled', defaultValue: true)
  bool enabled;

  // 自定义变量说明
  @JsonKey(name: 'variable_comment')
  String? variableComment;

  // js库
  @override
  @JsonKey(name: 'js_lib')
  String? jsLib;

  // 启用okhttp CookieJar 自动保存每次请求的cookie
  @override
  @JsonKey(name: 'enabled_cookie_jar', defaultValue: true)
  bool enabledCookieJar;

  // 并发率
  @override
  @JsonKey(name: 'concurrent_rate')
  String? concurrentRate;

  // 请求头
  @override
  @JsonKey(name: 'header')
  String? header;

  // 登录地址
  @override
  @JsonKey(name: 'login_url')
  String? loginUrl;

  // 登录Ui
  @override
  @JsonKey(name: 'login_ui')
  String? loginUi;

  // 登录检测js
  @JsonKey(name: 'login_check_js')
  String? loginCheckJs;

  // 封面解密js
  @JsonKey(name: 'cover_decode_js')
  String? coverDecodeJs;

  // 分类Url
  @JsonKey(name: 'sort_url')
  String? sortUrl;

  // 是否单url源
  @JsonKey(name: 'single_url', defaultValue: false)
  bool singleUrl;

  // 列表样式,0,1,2
  @JsonKey(name: 'article_style', defaultValue: 0)
  int articleStyle;

  // 列表规则
  @JsonKey(name: 'rule_articles')
  String? ruleArticles;

  // 下一页规则
  @JsonKey(name: 'rule_next_page')
  String? ruleNextPage;

  // 标题规则
  @JsonKey(name: 'rule_title')
  String? ruleTitle;

  // 发布日期规则
  @JsonKey(name: 'rule_pub_date')
  String? rulePubDate;

  // 描述规则
  @JsonKey(name: 'rule_description')
  String? ruleDescription;

  // 图片规则
  @JsonKey(name: 'rule_image')
  String? ruleImage;

  // 链接规则
  @JsonKey(name: 'rule_link')
  String? ruleLink;

  // 正文规则
  @JsonKey(name: 'rule_content')
  String? ruleContent;

  // 正文url白名单
  @JsonKey(name: 'content_whitelist')
  String? contentWhitelist;

  // 正文url黑名单
  @JsonKey(name: 'content_blacklist')
  String? contentBlacklist;

  // 跳转url拦截
  @JsonKey(name: 'should_override_url_loading')
  String? shouldOverrideUrlLoading;

  // webView样式
  @JsonKey(name: 'style')
  String? style;

  // 启动页样式（对齐上游 RssSource.startStyle）
  @JsonKey(name: 'start_style')
  String? startStyle;

  // 启动页 HTML（对齐上游 RssSource.startHtml）
  @JsonKey(name: 'start_html')
  String? startHtml;

  // 启动页 JS（对齐上游 RssSource.startJs）
  @JsonKey(name: 'start_js')
  String? startJs;

  // 预加载 JS（对齐上游 RssSource.preloadJs）
  @JsonKey(name: 'preload_js')
  String? preloadJs;

  // 订阅源搜索地址（对齐上游 RssSource.searchUrl）
  @JsonKey(name: 'search_url')
  String? searchUrl;

  // 正文下一页规则（对齐上游 RssSource.nextContentUrl）
  @JsonKey(name: 'next_content_url')
  String? nextContentUrl;

  // 类型：0网页 1图片 2视频（对齐上游 RssArticle.type / RssSource.type）
  @JsonKey(name: 'type', defaultValue: 0)
  int type;

  // 是否优先使用缓存（对齐上游 RssSource.cacheFirst）
  @JsonKey(name: 'cache_first', defaultValue: false)
  bool cacheFirst;

  // 启用js
  @JsonKey(name: 'enable_js', defaultValue: true)
  bool enableJs;

  // 使用baseUrl加载
  @JsonKey(name: 'load_with_base_url', defaultValue: true)
  bool loadWithBaseUrl;

  // 注入js
  @JsonKey(name: 'inject_js')
  String? injectJs;

  // 最后更新时间，用于排序
  @JsonKey(name: 'last_update_time', defaultValue: 0)
  int lastUpdateTime;

  // 自定义排序
  /// 是否预加载文章列表（对应上游 preload）
  @JsonKey(name: 'preload', defaultValue: false)
  bool preload;

  /// 是否记录阅读时长（对应上游 enableReadRecord，默认开）
  @JsonKey(name: 'enable_read_record', defaultValue: true)
  bool enableReadRecord;

  /// 阅读页是否显示网页日志（对应上游 showWebLog）
  @JsonKey(name: 'show_web_log', defaultValue: false)
  bool showWebLog;

  @JsonKey(name: 'custom_order', defaultValue: 0)
  int customOrder;

  RssSource({
    this.sourceUrl = '',
    this.sourceName = '',
    this.sourceIcon = '',
    this.sourceGroup,
    this.sourceComment,
    this.enabled = true,
    this.variableComment,
    this.jsLib,
    this.enabledCookieJar = true,
    this.concurrentRate,
    this.header,
    this.loginUrl,
    this.loginUi,
    this.loginCheckJs,
    this.coverDecodeJs,
    this.sortUrl,
    this.singleUrl = false,
    this.articleStyle = 0,
    this.ruleArticles,
    this.ruleNextPage,
    this.ruleTitle,
    this.rulePubDate,
    this.ruleDescription,
    this.ruleImage,
    this.ruleLink,
    this.ruleContent,
    this.contentWhitelist,
    this.contentBlacklist,
    this.shouldOverrideUrlLoading,
    this.style,
    this.startStyle,
    this.startHtml,
    this.startJs,
    this.preloadJs,
    this.searchUrl,
    this.nextContentUrl,
    this.type = 0,
    this.cacheFirst = false,
    this.enableJs = true,
    this.loadWithBaseUrl = true,
    this.injectJs,
    this.lastUpdateTime = 0,
    this.customOrder = 0,
    this.preload = false,
    this.enableReadRecord = true,
    this.showWebLog = false,
  });

  /// 从 JSON 反序列化，兼容 camelCase（原项目格式）和 snake_case（数据库格式）
  ///
  /// 原项目 GSON 使用 camelCase 键名（如 sourceUrl），
  /// Flutter json_serializable 使用 snake_case（如 source_url）。
  /// 此方法先转换键名再反序列化，确保两种格式都能正确解析。
  factory RssSource.fromJson(Map<String, dynamic> json) {
    // loginUi 可能是 List（原项目兼容处理：List→JSON字符串）
    if (json['loginUi'] is List) {
      json = Map<String, dynamic>.from(json);
      json['loginUi'] = jsonEncode(json['loginUi']);
    }
    return _$RssSourceFromJson(JsonUtils.camelToSnakeKeys(json));
  }

  /// 序列化为 JSON，排除 JsExtensions.source 字段
  ///
  /// source 字段来自 JsExtensions mixin，是运行时 JS 执行上下文属性，
  /// 不是数据字段，原项目 GSON 不会序列化它。
  /// 如果 source 被设置为非序列化对象，jsonEncode 会因循环引用而崩溃。
  Map<String, dynamic> toJson() {
    final json = _$RssSourceToJson(this);
    json.remove('source'); // 排除 JsExtensions.source 字段
    return json;
  }

  /// 获取标签（名称）
  @override
  String getTag() => sourceName;

  /// 获取键（URL）
  @override
  String getKey() => sourceUrl;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is RssSource && other.sourceUrl == sourceUrl;
  }

  @override
  int get hashCode => sourceUrl.hashCode;

  /// 判断两个源是否相等（详细比较）
  bool equal(RssSource other) {
    return _equalString(sourceUrl, other.sourceUrl) &&
        _equalString(sourceName, other.sourceName) &&
        _equalString(sourceIcon, other.sourceIcon) &&
        enabled == other.enabled &&
        _equalString(sourceGroup, other.sourceGroup) &&
        enabledCookieJar == other.enabledCookieJar &&
        _equalString(sourceComment, other.sourceComment) &&
        _equalString(concurrentRate, other.concurrentRate) &&
        _equalString(header, other.header) &&
        _equalString(loginUrl, other.loginUrl) &&
        _equalString(loginUi, other.loginUi) &&
        _equalString(loginCheckJs, other.loginCheckJs) &&
        _equalString(coverDecodeJs, other.coverDecodeJs) &&
        _equalString(sortUrl, other.sortUrl) &&
        singleUrl == other.singleUrl &&
        articleStyle == other.articleStyle &&
        _equalString(ruleArticles, other.ruleArticles) &&
        _equalString(ruleNextPage, other.ruleNextPage) &&
        _equalString(ruleTitle, other.ruleTitle) &&
        _equalString(rulePubDate, other.rulePubDate) &&
        _equalString(ruleDescription, other.ruleDescription) &&
        _equalString(ruleLink, other.ruleLink) &&
        _equalString(ruleContent, other.ruleContent) &&
        enableJs == other.enableJs &&
        loadWithBaseUrl == other.loadWithBaseUrl &&
        _equalString(variableComment, other.variableComment) &&
        _equalString(style, other.style) &&
        _equalString(injectJs, other.injectJs);
  }

  bool _equalString(String? a, String? b) {
    return a == b || ((a == null || a.isEmpty) && (b == null || b.isEmpty));
  }

  /// 获取显示的名称和分组
  String getDisplayNameGroup() {
    if (sourceGroup == null || sourceGroup!.isEmpty) {
      return sourceName;
    }
    return '$sourceName ($sourceGroup)';
  }

  /// 添加分组（对应原项目 `RssSource.kt:157-165`）
  ///
  /// 原项目是 `splitNotBlank(splitGroupRegex).toHashSet()` 后 `addAll` 再
  /// `TextUtils.join(",", it)`，末尾 `if (sourceGroup.isNullOrBlank())
  /// sourceGroup = groups` —— 赋的是**原始 [groups]**，不是 split+join 后的
  /// （改前 else 分支多做了一次 split+join，会丢掉空段之外还可能改内容）。
  /// 另：`toHashSet()` 是 `java.util.HashSet`，迭代顺序不是插入序，用
  /// [javaHashSetOrder] 复刻。
  RssSource addGroup(String groups) {
    final current = sourceGroup;
    if (current != null) {
      final parts = current.splitNotBlankByRegex(AppPattern.splitGroupRegex);
      // 与 BookSource.addGroup 同：先对「原分组」toHashSet()（容量按它的长度），
      // 再 addAll 新分组。
      final set = JavaHashSet(javaMapCapacity(parts.length));
      set.addAll(parts);
      set.addAll(groups.splitNotBlankByRegex(AppPattern.splitGroupRegex));
      sourceGroup = set.toList().join(',');
    }
    if (sourceGroup == null || sourceGroup!.isEmpty) {
      sourceGroup = groups;
    }
    return this;
  }

  /// 移除分组（对应原项目 `RssSource.kt:167-172`）
  RssSource removeGroup(String groups) {
    final current = sourceGroup;
    if (current != null) {
      final remaining = javaHashSetOrder(
        current.splitNotBlankByRegex(AppPattern.splitGroupRegex),
      );
      final removeGroups =
          groups.splitNotBlankByRegex(AppPattern.splitGroupRegex).toSet();
      sourceGroup =
          remaining.where((g) => !removeGroups.contains(g)).join(',');
    }
    return this;
  }

  /// 获取显示的变量注释
  String getDisplayVariableComment(String otherComment) {
    if (variableComment == null || variableComment!.isEmpty) {
      return otherComment;
    }
    return '$variableComment\n$otherComment';
  }

  /// 复制并修改
  RssSource copyWith({
    String? sourceUrl,
    String? sourceName,
    String? sourceIcon,
    String? sourceGroup,
    String? sourceComment,
    bool? enabled,
    String? variableComment,
    String? jsLib,
    bool? enabledCookieJar,
    String? concurrentRate,
    String? header,
    String? loginUrl,
    String? loginUi,
    String? loginCheckJs,
    String? coverDecodeJs,
    String? sortUrl,
    bool? singleUrl,
    int? articleStyle,
    String? ruleArticles,
    String? ruleNextPage,
    String? ruleTitle,
    String? rulePubDate,
    String? ruleDescription,
    String? ruleImage,
    String? ruleLink,
    String? ruleContent,
    String? contentWhitelist,
    String? contentBlacklist,
    String? shouldOverrideUrlLoading,
    String? style,
    String? startStyle,
    String? startHtml,
    String? startJs,
    String? preloadJs,
    String? searchUrl,
    String? nextContentUrl,
    int? type,
    bool? cacheFirst,
    bool? enableJs,
    bool? loadWithBaseUrl,
    String? injectJs,
    int? lastUpdateTime,
    int? customOrder,
    bool? preload,
    bool? enableReadRecord,
    bool? showWebLog,
  }) {
    return RssSource(
      sourceUrl: sourceUrl ?? this.sourceUrl,
      sourceName: sourceName ?? this.sourceName,
      sourceIcon: sourceIcon ?? this.sourceIcon,
      sourceGroup: sourceGroup ?? this.sourceGroup,
      sourceComment: sourceComment ?? this.sourceComment,
      enabled: enabled ?? this.enabled,
      variableComment: variableComment ?? this.variableComment,
      jsLib: jsLib ?? this.jsLib,
      enabledCookieJar: enabledCookieJar ?? this.enabledCookieJar,
      concurrentRate: concurrentRate ?? this.concurrentRate,
      header: header ?? this.header,
      loginUrl: loginUrl ?? this.loginUrl,
      loginUi: loginUi ?? this.loginUi,
      loginCheckJs: loginCheckJs ?? this.loginCheckJs,
      coverDecodeJs: coverDecodeJs ?? this.coverDecodeJs,
      sortUrl: sortUrl ?? this.sortUrl,
      singleUrl: singleUrl ?? this.singleUrl,
      articleStyle: articleStyle ?? this.articleStyle,
      ruleArticles: ruleArticles ?? this.ruleArticles,
      ruleNextPage: ruleNextPage ?? this.ruleNextPage,
      ruleTitle: ruleTitle ?? this.ruleTitle,
      rulePubDate: rulePubDate ?? this.rulePubDate,
      ruleDescription: ruleDescription ?? this.ruleDescription,
      ruleImage: ruleImage ?? this.ruleImage,
      ruleLink: ruleLink ?? this.ruleLink,
      ruleContent: ruleContent ?? this.ruleContent,
      contentWhitelist: contentWhitelist ?? this.contentWhitelist,
      contentBlacklist: contentBlacklist ?? this.contentBlacklist,
      shouldOverrideUrlLoading:
          shouldOverrideUrlLoading ?? this.shouldOverrideUrlLoading,
      style: style ?? this.style,
      startStyle: startStyle ?? this.startStyle,
      startHtml: startHtml ?? this.startHtml,
      startJs: startJs ?? this.startJs,
      preloadJs: preloadJs ?? this.preloadJs,
      searchUrl: searchUrl ?? this.searchUrl,
      nextContentUrl: nextContentUrl ?? this.nextContentUrl,
      type: type ?? this.type,
      cacheFirst: cacheFirst ?? this.cacheFirst,
      enableJs: enableJs ?? this.enableJs,
      loadWithBaseUrl: loadWithBaseUrl ?? this.loadWithBaseUrl,
      injectJs: injectJs ?? this.injectJs,
      lastUpdateTime: lastUpdateTime ?? this.lastUpdateTime,
      customOrder: customOrder ?? this.customOrder,
      preload: preload ?? this.preload,
      enableReadRecord: enableReadRecord ?? this.enableReadRecord,
      showWebLog: showWebLog ?? this.showWebLog,
    );
  }
}
