import 'package:json_annotation/json_annotation.dart';

import 'dart:convert';

import '../../constants/constants.dart'; // AppPattern
import '../../utils/json_utils.dart'; // JsonUtils
import '../../utils/java_hash_set.dart'; // javaHashSetOrder（对齐 toHashSet 顺序）
import '../../utils/string_extensions.dart'; // splitNotBlankByRegex
import 'rule/toc_rule.dart';
import 'rule/explore_rule.dart';
import 'rule/search_rule.dart';
import 'rule/book_info_rule.dart';
import 'rule/content_rule.dart';
import 'rule/review_rule.dart';
export 'rule/explore_rule.dart';
export 'rule/search_rule.dart';
export 'rule/book_info_rule.dart';
export 'rule/content_rule.dart';
export 'rule/review_rule.dart';
import 'base_source.dart';
import '../../helpers/js_extensions.dart';

part 'book_source.g.dart';

/// 书源实体类 - 对应原 Android 项目的 BookSource.kt
///
/// **原项目架构**: BookSource implements BaseSource (interface extends JsExtensions)
/// **Flutter 实现**: BookSource with JsExtensions, BaseSource (mixin 组合,模拟多重继承)
@JsonSerializable()
class BookSource with JsExtensions, BaseSource {
  // 地址，包括 http/https
  @JsonKey(name: 'book_source_url', defaultValue: '')
  String bookSourceUrl;

  // 名称
  @JsonKey(name: 'book_source_name', defaultValue: '')
  String bookSourceName;

  // 分组
  @JsonKey(name: 'book_source_group')
  String? bookSourceGroup;

  // 类型，0 文本，1 音频, 2 图片, 3 文件
  @JsonKey(name: 'book_source_type', defaultValue: 0)
  int bookSourceType;

  // 详情页url正则
  @JsonKey(name: 'book_url_pattern')
  String? bookUrlPattern;

  // 手动排序编号
  @JsonKey(name: 'custom_order', defaultValue: 0)
  int customOrder;

  // 是否启用
  @JsonKey(name: 'enabled', defaultValue: true)
  bool enabled;

  // 启用发现
  @JsonKey(name: 'enabled_explore', defaultValue: true)
  bool enabledExplore;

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

  // 登录UI
  @override
  @JsonKey(name: 'login_ui')
  String? loginUi;

  // 登录检测js
  @JsonKey(name: 'login_check_js')
  String? loginCheckJs;

  // 封面解密js
  @JsonKey(name: 'cover_decode_js')
  String? coverDecodeJs;

  // 注释
  @JsonKey(name: 'book_source_comment')
  String? bookSourceComment;

  // 自定义变量说明
  @JsonKey(name: 'variable_comment')
  String? variableComment;

  // 最后更新时间，用于排序
  @JsonKey(name: 'last_update_time', defaultValue: 0)
  int lastUpdateTime;

  // 响应时间，用于排序
  @JsonKey(name: 'respond_time', defaultValue: 180000)
  int respondTime;

  // 智能排序的权重
  @JsonKey(name: 'weight', defaultValue: 0)
  int weight;

  // 发现url
  @JsonKey(name: 'explore_url')
  String? exploreUrl;

  // 发现筛选规则
  @JsonKey(name: 'explore_screen')
  String? exploreScreen;

  // 发现规则
  @JsonKey(name: 'rule_explore')
  ExploreRule? ruleExplore;

  // 搜索url
  @JsonKey(name: 'search_url')
  String? searchUrl;

  // 搜索规则
  @JsonKey(name: 'rule_search')
  SearchRule? ruleSearch;

  // 书籍信息页规则
  @JsonKey(name: 'rule_book_info')
  BookInfoRule? ruleBookInfo;

  // 目录页规则
  @JsonKey(name: 'rule_toc')
  TocRule? ruleToc;

  // 正文页规则
  @JsonKey(name: 'rule_content')
  ContentRule? ruleContent;

  // 段评规则
  @JsonKey(name: 'rule_review')
  ReviewRule? ruleReview;

  // JS 单文件书源源码（非空即 JS 书源，读取走 JS 函数而非规则）
  @JsonKey(name: 'main_js')
  String? mainJs;

  /// 是否监听事件来执行回调规则（对应上游 BookSource.eventListener）
  @JsonKey(name: 'event_listener', defaultValue: false)
  bool eventListener;

  /// 由书源控制的自定义按钮（对应上游 BookSource.customButton）
  @JsonKey(name: 'custom_button', defaultValue: false)
  bool customButton;

  BookSource({
    this.bookSourceUrl = '',
    this.bookSourceName = '',
    this.bookSourceGroup,
    this.bookSourceType = 0,
    this.bookUrlPattern,
    this.customOrder = 0,
    this.enabled = true,
    this.enabledExplore = true,
    this.jsLib,
    this.enabledCookieJar = true,
    this.concurrentRate,
    this.header,
    this.loginUrl,
    this.loginUi,
    this.loginCheckJs,
    this.coverDecodeJs,
    this.bookSourceComment,
    this.variableComment,
    this.lastUpdateTime = 0,
    this.respondTime = 180000,
    this.weight = 0,
    this.exploreUrl,
    this.exploreScreen,
    this.ruleExplore,
    this.searchUrl,
    this.ruleSearch,
    this.ruleBookInfo,
    this.ruleToc,
    this.ruleContent,
    this.ruleReview,
    this.mainJs,
    this.eventListener = false,
    this.customButton = false,
  });

  /// 从 JSON 反序列化，兼容 camelCase（原项目格式）和 snake_case（数据库格式）
  ///
  /// 顶层键使用 `camelToSnakeKeys` 转 snake_case（对齐数据库字段名）。
  /// 嵌套规则对象（rule_search、rule_explore 等）的 fromJson 方法期望
  /// camelCase 键名（如 `bookList`），但部分导入 JSON 文件使用 snake_case
  /// （如 `book_list`），会导致解析失败返回 null。
  /// 此处对嵌套规则 Map 调用 `snakeToCamelKeys` 转换为 camelCase，
  /// 确保无论输入使用哪种格式，嵌套规则对象的 fromJson 都能正确解析。
  factory BookSource.fromJson(Map<String, dynamic> json) {
    // loginUi 可能是 List（原项目兼容处理：List→JSON字符串）
    if (json['loginUi'] is List) {
      json = Map<String, dynamic>.from(json);
      json['loginUi'] = jsonEncode(json['loginUi']);
    }
    final snakeJson = JsonUtils.camelToSnakeKeys(json);
    // 转换嵌套规则对象的键为 camelCase（rule_search、rule_explore 等）
    const ruleKeys = [
      'rule_explore',
      'rule_search',
      'rule_book_info',
      'rule_toc',
      'rule_content',
      'rule_review',
    ];
    for (final ruleKey in ruleKeys) {
      final rule = snakeJson[ruleKey];
      if (rule is Map<String, dynamic>) {
        snakeJson[ruleKey] = JsonUtils.snakeToCamelKeys(rule);
      } else if (rule is Map) {
        // 兼容 _Map<dynamic, dynamic> 类型（来自 isolate 解码）
        snakeJson[ruleKey] = JsonUtils.snakeToCamelKeys(
          Map<String, dynamic>.from(rule),
        );
      }
    }
    return _$BookSourceFromJson(snakeJson);
  }

  /// 序列化为 JSON，排除 JsExtensions.source 字段
  ///
  /// source 字段来自 JsExtensions mixin，是运行时 JS 执行上下文属性，
  /// 不是数据字段，原项目 GSON 不会序列化它。
  ///
  /// 修复：json_serializable 生成的 _$BookSourceToJson 不会递归调用嵌套规则对象的
  /// toJson（直接放 ExploreRule/SearchRule/... 实例），导致 BookSource.fromJson(toJson())
  /// 在 cast `json['rule_explore'] as Map<String, dynamic>` 时失败
  /// （type 'ExploreRule' is not a subtype of type 'Map< String, dynamic> '）。
  /// 此处手动递归调用嵌套对象的 toJson，确保所有字段为 Map< String, dynamic >。
  Map<String, dynamic> toJson() {
    final json = _$BookSourceToJson(this);
    json.remove('source'); // 排除 JsExtensions.source 字段
    // 手动递归序列化嵌套规则对象（json_serializable 生成器问题）
    if (ruleExplore != null) {
      json['rule_explore'] = ruleExplore!.toJson();
    }
    if (ruleSearch != null) {
      json['rule_search'] = ruleSearch!.toJson();
    }
    if (ruleBookInfo != null) {
      json['rule_book_info'] = ruleBookInfo!.toJson();
    }
    if (ruleToc != null) {
      json['rule_toc'] = ruleToc!.toJson();
    }
    if (ruleContent != null) {
      json['rule_content'] = ruleContent!.toJson();
    }
    if (ruleReview != null) {
      json['rule_review'] = ruleReview!.toJson();
    }
    return json;
  }

  /// 获取搜索规则
  SearchRule getSearchRule() {
    return ruleSearch ?? SearchRule();
  }

  /// 获取发现规则
  ExploreRule getExploreRule() {
    return ruleExplore ?? ExploreRule();
  }

  /// 获取书籍信息规则
  BookInfoRule getBookInfoRule() {
    return ruleBookInfo ?? BookInfoRule();
  }

  /// 获取目录规则
  TocRule getTocRule() {
    return ruleToc ?? const TocRule();
  }

  /// 获取内容规则
  ContentRule getContentRule() {
    return ruleContent ?? ContentRule();
  }

  /// 是否支持批量正文（对应上游 BookSource.supportContentBatch）
  ///
  /// - 批量上限必须 > 1；
  /// - JS 源看 `config.maxBatchSize` 与 `getContentBatch` 函数；
  ///   普通书源还要有 `contentBatch` 规则。
  bool supportContentBatch() {
    final rule = getContentRule();
    if (rule.maxBatchSize <= 1) return false;
    if (isJsSource) return true;
    final contentBatch = rule.contentBatch;
    return contentBatch != null && contentBatch.trim().isNotEmpty;
  }

  /// 批量大小（对应上游 BookSource.MAX_CONTENT_BATCH_SIZE = 50）
  int contentBatchSize() {
    if (!supportContentBatch()) return 1;
    return getContentRule().maxBatchSize.clamp(1, maxContentBatchSize);
  }

  /// 单批章节数上限（对应上游 BookSource.kt Line 303）
  static const int maxContentBatchSize = 50;

  /// 获取显示名称和分组
  String getDisPlayNameGroup() {
    if (bookSourceGroup == null || bookSourceGroup!.isEmpty) {
      return bookSourceName;
    }
    return '$bookSourceName ($bookSourceGroup)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is BookSource && other.bookSourceUrl == bookSourceUrl;
  }

  @override
  int get hashCode => bookSourceUrl.hashCode;

  BookSource copyWith({
    String? bookSourceUrl,
    String? bookSourceName,
    String? bookSourceGroup,
    int? bookSourceType,
    String? bookUrlPattern,
    int? customOrder,
    bool? enabled,
    bool? enabledExplore,
    String? jsLib,
    bool? enabledCookieJar,
    String? concurrentRate,
    String? header,
    String? loginUrl,
    String? loginUi,
    String? loginCheckJs,
    String? coverDecodeJs,
    String? bookSourceComment,
    String? variableComment,
    int? lastUpdateTime,
    int? respondTime,
    int? weight,
    String? exploreUrl,
    String? exploreScreen,
    ExploreRule? ruleExplore,
    String? searchUrl,
    SearchRule? ruleSearch,
    BookInfoRule? ruleBookInfo,
    TocRule? ruleToc,
    ContentRule? ruleContent,
    ReviewRule? ruleReview,
    String? mainJs,
    bool? eventListener,
    bool? customButton,
  }) {
    return BookSource(
      bookSourceUrl: bookSourceUrl ?? this.bookSourceUrl,
      bookSourceName: bookSourceName ?? this.bookSourceName,
      bookSourceGroup: bookSourceGroup ?? this.bookSourceGroup,
      bookSourceType: bookSourceType ?? this.bookSourceType,
      bookUrlPattern: bookUrlPattern ?? this.bookUrlPattern,
      customOrder: customOrder ?? this.customOrder,
      enabled: enabled ?? this.enabled,
      enabledExplore: enabledExplore ?? this.enabledExplore,
      jsLib: jsLib ?? this.jsLib,
      enabledCookieJar: enabledCookieJar ?? this.enabledCookieJar,
      concurrentRate: concurrentRate ?? this.concurrentRate,
      header: header ?? this.header,
      loginUrl: loginUrl ?? this.loginUrl,
      loginUi: loginUi ?? this.loginUi,
      loginCheckJs: loginCheckJs ?? this.loginCheckJs,
      coverDecodeJs: coverDecodeJs ?? this.coverDecodeJs,
      bookSourceComment: bookSourceComment ?? this.bookSourceComment,
      variableComment: variableComment ?? this.variableComment,
      lastUpdateTime: lastUpdateTime ?? this.lastUpdateTime,
      respondTime: respondTime ?? this.respondTime,
      weight: weight ?? this.weight,
      exploreUrl: exploreUrl ?? this.exploreUrl,
      exploreScreen: exploreScreen ?? this.exploreScreen,
      ruleExplore: ruleExplore ?? this.ruleExplore,
      searchUrl: searchUrl ?? this.searchUrl,
      ruleSearch: ruleSearch ?? this.ruleSearch,
      ruleBookInfo: ruleBookInfo ?? this.ruleBookInfo,
      ruleToc: ruleToc ?? this.ruleToc,
      ruleContent: ruleContent ?? this.ruleContent,
      ruleReview: ruleReview ?? this.ruleReview,
      mainJs: mainJs ?? this.mainJs,
      eventListener: eventListener ?? this.eventListener,
      customButton: customButton ?? this.customButton,
    );
  }

  // ==================== 书源辅助方法（对应原项目 BookSource.kt）====================

  /// 获取内容规则Map（用于WebBook）
  Map<String, String?> getContentRuleMap() {
    final rule = getContentRule();
    return {
      'content': rule.content,
      'subContent': rule.subContent,
      'title': rule.title,
      'nextContentUrl': rule.nextContentUrl,
      'webJs': rule.webJs,
      'sourceRegex': rule.sourceRegex,
      'replaceRegex': rule.replaceRegex,
      'imageStyle': rule.imageStyle,
      'imageDecode': rule.imageDecode,
      'payAction': rule.payAction,
      'callBackJs': rule.callBackJs,
      'contentBatch': rule.contentBatch,
    };
  }

  /// 添加分组（对应原项目 `BookSource.kt:166-173`）
  ///
  /// 原项目是 `splitNotBlank(splitGroupRegex).toHashSet()` 后 `addAll` 再
  /// `TextUtils.join(",", it)`。两个易错点：
  /// ① `splitNotBlank` 会 **trim** 每一项（改前只在 where 里 trim 判空，
  ///    留下的是带空格的原串）；
  /// ② `toHashSet()` 是 `java.util.HashSet`，迭代顺序**不是插入序**，
  ///    而这个顺序会被 join 写回 `bookSourceGroup` 字段，故用
  ///    [javaHashSetOrder] 复刻（改前用 `.toSet()`，得到的是插入序）。
  void addGroup(String groups) {
    final current = bookSourceGroup;
    if (current != null) {
      final parts = current.splitNotBlankByRegex(AppPattern.splitGroupRegex);
      // 原项目是先对「原分组」toHashSet()，再 addAll 新分组——
      // HashSet 的初始容量取决于**第一个**列表的长度，扩容也发生在 addAll 阶段，
      // 所以不能把两个列表拼起来再一次性建集。
      final set = JavaHashSet(javaMapCapacity(parts.length));
      set.addAll(parts);
      set.addAll(groups.splitNotBlankByRegex(AppPattern.splitGroupRegex));
      bookSourceGroup = set.toList().join(',');
    }
    if (bookSourceGroup == null || bookSourceGroup!.isEmpty) {
      bookSourceGroup = groups;
    }
  }

  /// 移除分组（对应原项目 `BookSource.kt:175-181`）
  ///
  /// 原项目没有判空分支：`removeAll` 后一律 `TextUtils.join(",", it)`，
  /// 全移除时得到空串而不是 null（改前写成了 null）。
  void removeGroup(String groups) {
    final current = bookSourceGroup;
    if (current != null) {
      final remaining = javaHashSetOrder(
        current.splitNotBlankByRegex(AppPattern.splitGroupRegex),
      );
      final removeGroups = groups
          .splitNotBlankByRegex(AppPattern.splitGroupRegex)
          .toSet();
      bookSourceGroup = remaining
          .where((g) => !removeGroups.contains(g))
          .join(',');
    }
  }

  /// 检查是否有指定分组（对应原项目 hasGroup）
  ///
  /// 原项目是 `it.indexOf(group) != -1`——[group] **不**做 trim，这里保持一致。
  bool hasGroup(String group) {
    final current = bookSourceGroup;
    if (current == null) return false;
    return current
        .splitNotBlankByRegex(AppPattern.splitGroupRegex)
        .contains(group);
  }

  /// 校验失败分组的稳定名称。
  ///
  /// 这些名称是持久化数据的一部分，不能跟随界面语言变化：
  /// 上游同样以固定中文分组名写入，本地化只用于错误文案。
  static const String checkGroupTimeout = '校验超时';
  static const String checkGroupJsInvalid = 'js失效';
  static const String checkGroupWebsiteInvalid = '网站失效';
  static const String checkGroupDomainInvalid = '域名失效';
  static const String checkGroupSearchInvalid = '搜索失效';
  static const String checkGroupExploreInvalid = '发现失效';
  static const String checkGroupSearchRuleEmpty = '搜索链接规则为空';
  static const String checkGroupExploreRuleEmpty = '发现规则为空';

  /// 把历史本地化分组名还原成稳定分组名。
  static String canonicalizeCheckGroup(String group) {
    const canonical = <String>[
      checkGroupTimeout,
      checkGroupJsInvalid,
      checkGroupWebsiteInvalid,
      checkGroupDomainInvalid,
      checkGroupSearchInvalid,
      checkGroupExploreInvalid,
      checkGroupSearchRuleEmpty,
      checkGroupExploreRuleEmpty,
    ];
    if (canonical.contains(group)) return group;
    const legacy = <String, String>{
      'check_source_timeout_invalid': checkGroupTimeout,
      'check_source_js_invalid': checkGroupJsInvalid,
      'check_source_website_invalid': checkGroupWebsiteInvalid,
      'check_source_domain_invalid': checkGroupDomainInvalid,
      'check_source_search_invalid': checkGroupSearchInvalid,
      'check_source_explore_invalid': checkGroupExploreInvalid,
      'check_source_search_rule_empty': checkGroupSearchRuleEmpty,
      'check_source_explore_rule_empty': checkGroupExploreRuleEmpty,
      // zh_TW/zh_HK 与中文简体相同，en/ja/pt/es/vi 沿用英文文案。
      'Check timeout': checkGroupTimeout,
      'JS error': checkGroupJsInvalid,
      'Website unreachable': checkGroupWebsiteInvalid,
      'Domain unavailable': checkGroupDomainInvalid,
      'ドメインが無効です': checkGroupDomainInvalid,
      'Domínio inválido': checkGroupDomainInvalid,
      'Dominio no válido': checkGroupDomainInvalid,
      'Tên miền không hợp lệ': checkGroupDomainInvalid,
      'Search failed': checkGroupSearchInvalid,
      'Explore failed': checkGroupExploreInvalid,
      'Search rule is empty': checkGroupSearchRuleEmpty,
      'Explore rule is empty': checkGroupExploreRuleEmpty,
    };
    return legacy[group] ?? group;
  }

  /// 移除无效分组（对应原项目 removeInvalidGroups）
  void removeInvalidGroups() {
    removeGroup(getInvalidGroupNames());
  }

  /// 移除错误注释（对应原项目 removeErrorComment）
  void removeErrorComment() {
    if (bookSourceComment == null || bookSourceComment!.isEmpty) {
      return;
    }

    final comments = bookSourceComment!
        .split('\n\n')
        .where((comment) => !comment.startsWith('// Error: '))
        .toList();

    bookSourceComment = comments.join('\n\n');
  }

  /// 添加错误注释（对应原项目 addErrorComment）
  ///
  /// 上游写的是 `localizedMessage`（单行）；本端 e.toString() 常含
  /// 堆栈换行，若原样写入，书源脚本 `eval(String(source.bookSourceComment))`
  /// 会把第二行当成代码并报 `SyntaxError: expecting ';'`。
  void addErrorComment(String error) {
    final oneLine = error.replaceAll(RegExp(r'\s+'), ' ').trim();
    final errorComment = '// Error: $oneLine';

    if (bookSourceComment == null || bookSourceComment!.isEmpty) {
      bookSourceComment = errorComment;
    } else {
      bookSourceComment = '$errorComment\n\n$bookSourceComment';
    }
  }

  /// 获取校验关键词（对应原项目 getCheckKeyword）
  String getCheckKeyword(String defaultKeyword) {
    final checkKeyWord = ruleSearch?.checkKeyWord;
    if (checkKeyWord != null && checkKeyWord.trim().isNotEmpty) {
      return checkKeyWord;
    }
    return defaultKeyword;
  }

  /// 获取无效分组名称（对应原项目 `BookSource.kt:217-222`）
  ///
  /// 原项目是 `toHashSet()?.filter { ... }?.joinToString()`。
  /// 注意 `joinToString()` 的默认分隔符是 **`", "`（带空格）**，不是 `","`；
  /// 且过滤前的顺序是 HashSet 的桶序。
  String getInvalidGroupNames() {
    final current = bookSourceGroup;
    if (current == null) return '';

    final invalidGroups =
        javaHashSetOrder(
          current.splitNotBlankByRegex(AppPattern.splitGroupRegex),
        ).where((group) {
          return group.contains('失效') || group == '校验超时';
        });

    return invalidGroups.join(', ');
  }

  /// 获取发现页分类JSON（对应原项目 BookSourceExtensions.kt exploreKindsJson Line 107-112）
  ///
  /// 原项目逻辑:
  /// ```kotlin
  /// fun BookSource.exploreKindsJson(): String {
  ///     val exploreKindsKey = getExploreKindsKey()
  ///     return aCache.getAsString(exploreKindsKey)?.takeIf { it.isJsonArray() }
  ///         ?: exploreUrl.takeIf { it.isJsonArray() }
  ///         ?: ""
  /// }
  /// ```
  ///
  /// 注意: 此处为同步版本，不检查 ACache（ACache 在 Flutter 中为异步）。
  /// 仅检查 exploreUrl 本身是否为 JSON 数组。
  /// JS 脚本的缓存结果请使用 book_source_extensions.dart 中的异步 exploreKindsJson()。
  String exploreKindsJson() {
    final url = exploreUrl;
    if (url != null && _isJsonArray(url)) {
      return url;
    }
    return '';
  }

  /// 检查字符串是否为 JSON 数组
  bool _isJsonArray(String str) {
    return str.trim().startsWith('[') && str.trim().endsWith(']');
  }

  /// 获取书籍类型（对应原项目 BookSourceExtensions.kt getBookType Line 114-121）
  ///
  /// 以二进制位区分类型，文件类型同时包含 text 和 webFile
  int getBookType() {
    switch (bookSourceType) {
      case BookSourceType.file:
        return BookType.text | BookType.webFile; // 8 | 128 = 136
      case BookSourceType.image:
        return BookType.image; // 64
      case BookSourceType.audio:
        return BookType.audio; // 32
      case BookSourceType.video:
        return BookType.video; // 4
      default:
        return BookType.text; // 8
    }
  }

  // ==================== BaseSource 接口方法（对应原项目 BaseSource.kt）====================

  /// 获取标签（对应原项目 getTag）
  /// 返回书源名称
  @override
  String getTag() {
    return bookSourceName;
  }

  /// 获取键（对应原项目 getKey）
  /// 返回书源URL
  @override
  String getKey() {
    return bookSourceUrl;
  }

  /// 获取显示变量注释（对应原项目 getDisplayVariableComment）
  ///
  /// [otherComment] 其他注释内容
  /// 如果 variableComment 为空，返回 otherComment
  /// 否则返回 "variableComment\notherComment"
  String getDisplayVariableComment(String otherComment) {
    if (variableComment == null || variableComment!.isEmpty) {
      return otherComment;
    }
    return '$variableComment\n$otherComment';
  }

  /// 深度比较两个书源是否相等（对应原项目 equal）
  ///
  /// 与 operator == 不同，此方法会：
  /// 1. 比较所有字段（包括规则类）
  /// 2. 将空字符串和 null 视为相等
  /// 3. 使用 getSearchRule() 等方法获取默认值进行比较
  bool equal(BookSource source) {
    return _equalStrings(bookSourceName, source.bookSourceName) &&
        _equalStrings(bookSourceUrl, source.bookSourceUrl) &&
        _equalStrings(bookSourceGroup, source.bookSourceGroup) &&
        bookSourceType == source.bookSourceType &&
        _equalStrings(bookUrlPattern, source.bookUrlPattern) &&
        _equalStrings(bookSourceComment, source.bookSourceComment) &&
        customOrder == source.customOrder &&
        enabled == source.enabled &&
        enabledExplore == source.enabledExplore &&
        enabledCookieJar == source.enabledCookieJar &&
        _equalStrings(variableComment, source.variableComment) &&
        _equalStrings(concurrentRate, source.concurrentRate) &&
        _equalStrings(jsLib, source.jsLib) &&
        _equalStrings(header, source.header) &&
        _equalStrings(loginUrl, source.loginUrl) &&
        _equalStrings(loginUi, source.loginUi) &&
        _equalStrings(loginCheckJs, source.loginCheckJs) &&
        _equalStrings(coverDecodeJs, source.coverDecodeJs) &&
        _equalStrings(exploreUrl, source.exploreUrl) &&
        _equalStrings(searchUrl, source.searchUrl) &&
        getSearchRule() == source.getSearchRule() &&
        getExploreRule() == source.getExploreRule() &&
        getBookInfoRule() == source.getBookInfoRule() &&
        getTocRule() == source.getTocRule() &&
        getContentRule() == source.getContentRule() &&
        _equalStrings(mainJs, source.mainJs);
  }

  /// 是否为 JS 单文件书源（对应上游 mainJs 非空判定）
  bool get isJsSource => (mainJs ?? '').isNotEmpty;

  /// 对应上游 BookSource.kt Line 265-267：JS 单文件书源的登录脚本就是
  /// 主脚本本身，而不是 loginUrl 里嵌的 `@js:`。
  ///
  /// 不覆写时 BaseSource.getLoginJs() 只从 loginUrl 取，JS 单文件书源的
  /// 登录流程会拿不到脚本而失效。
  @override
  String? getLoginJs() {
    if (isJsSource) return mainJs;
    return super.getLoginJs();
  }

  /// 辅助方法：比较两个字符串，将空字符串和 null 视为相等
  bool _equalStrings(String? a, String? b) {
    return a == b || ((a == null || a.isEmpty) && (b == null || b.isEmpty));
  }
}
