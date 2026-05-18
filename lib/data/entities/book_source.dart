import 'package:json_annotation/json_annotation.dart';
import 'dart:convert';
import '../../constants/constants.dart'; // AppPattern
import 'rule/explore_kind.dart';
import 'rule/toc_rule.dart'; // 添加 TocRule 导入
import 'rule/explore_rule.dart'; // 添加 ExploreRule 导入
import 'rule/search_rule.dart'; // 添加 SearchRule 导入
import 'rule/book_info_rule.dart'; // 添加 BookInfoRule 导入
import 'rule/content_rule.dart'; // 添加 ContentRule 导入
import 'rule/review_rule.dart'; // 添加 ReviewRule 导入
import 'base_source.dart'; // 添加 BaseSource 导入
import '../../helpers/js_extensions.dart'; // 添加 JsExtensions 导入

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
  });

  factory BookSource.fromJson(Map<String, dynamic> json) =>
      _$BookSourceFromJson(json);
  Map<String, dynamic> toJson() => _$BookSourceToJson(this);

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
    return ruleToc ?? TocRule();
  }

  /// 获取内容规则
  ContentRule getContentRule() {
    return ruleContent ?? ContentRule();
  }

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
    );
  }

  // ==================== 书源辅助方法（对应原项目 BookSource.kt）====================

  /// 获取内容规则Map（用于WebBook）
  Map<String, String?> getContentRuleMap() {
    final rule = getContentRule();
    return {
      'content': rule.content,
      'title': rule.title,
      'nextContentUrl': rule.nextContentUrl,
      'webJs': rule.webJs,
      'sourceRegex': rule.sourceRegex,
      'replaceRegex': rule.replaceRegex,
      'imageStyle': rule.imageStyle,
      'imageDecode': rule.imageDecode,
      'payAction': rule.payAction,
    };
  }

  /// 添加分组（对应原项目 addGroup）
  void addGroup(String groups) {
    final groupList =
        bookSourceGroup
            ?.split(AppPattern.splitGroupRegex)
            .where((g) => g.trim().isNotEmpty)
            .toSet() ??
        <String>{};

    final newGroups = groups
        .split(AppPattern.splitGroupRegex)
        .where((g) => g.trim().isNotEmpty);

    groupList.addAll(newGroups);
    bookSourceGroup = groupList.join(',');

    if (bookSourceGroup == null || bookSourceGroup!.isEmpty) {
      bookSourceGroup = groups;
    }
  }

  /// 移除分组（对应原项目 removeGroup）
  void removeGroup(String groups) {
    final groupList =
        bookSourceGroup
            ?.split(AppPattern.splitGroupRegex)
            .where((g) => g.trim().isNotEmpty)
            .toSet() ??
        <String>{};

    final removeGroups = groups
        .split(AppPattern.splitGroupRegex)
        .where((g) => g.trim().isNotEmpty)
        .toSet();

    groupList.removeAll(removeGroups);
    bookSourceGroup = groupList.isEmpty ? null : groupList.join(',');
  }

  /// 检查是否有指定分组（对应原项目 hasGroup）
  bool hasGroup(String group) {
    final groupList = bookSourceGroup
        ?.split(AppPattern.splitGroupRegex)
        .where((g) => g.trim().isNotEmpty)
        .toSet();

    return groupList?.contains(group) ?? false;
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
  void addErrorComment(String error) {
    final errorComment = '// Error: $error';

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

  /// 获取无效分组名称（对应原项目 getInvalidGroupNames）
  String getInvalidGroupNames() {
    final groupList = bookSourceGroup
        ?.split(AppPattern.splitGroupRegex)
        .where((g) => g.trim().isNotEmpty)
        .toSet();

    if (groupList == null) {
      return '';
    }

    final invalidGroups = groupList.where((group) {
      return group.contains('失效') || group == '校验超时';
    });

    return invalidGroups.join(',');
  }

  /// 获取发现分类列表（对应原项目 exploreKinds）
  List<ExploreKind> getExploreKinds() {
    if (exploreUrl == null || exploreUrl!.isEmpty) {
      return [];
    }

    try {
      var ruleStr = exploreUrl!;

      // 检查是否为 JSON 数组
      if (_isJsonArray(ruleStr)) {
        // 解析 JSON 数组
        final List<dynamic> jsonList = jsonDecode(ruleStr);
        return jsonList.map((item) {
          if (item is Map<String, dynamic>) {
            return ExploreKind.fromJson(item);
          }
          return ExploreKind(title: item.toString());
        }).toList();
      } else {
        // 解析字符串格式：title1::url1&&title2::url2
        final kinds = <ExploreKind>[];
        final kindStrs = ruleStr.split(RegExp(r'(&&|\n)+'));

        for (final kindStr in kindStrs) {
          if (kindStr.isEmpty) continue;

          final kindCfg = kindStr.split('::');
          final title = kindCfg.first;
          final url = kindCfg.length > 1 ? kindCfg[1] : null;

          kinds.add(ExploreKind(title: title, url: url));
        }

        return kinds;
      }
    } catch (e) {
      print('BookSource.getExploreKinds - 解析失败: $e');
      // 返回错误分类
      return [ExploreKind(title: 'ERROR:$e', url: e.toString())];
    }
  }

  /// 获取发现页分类JSON（对应原项目 exploreKindsJson）
  String exploreKindsJson() {
    if (exploreUrl == null || exploreUrl!.isEmpty) {
      return '';
    }

    return exploreUrl!;
  }

  /// 检查字符串是否为 JSON 数组
  bool _isJsonArray(String str) {
    return str.trim().startsWith('[') && str.trim().endsWith(']');
  }

  /// 获取书籍类型（对应原项目 getBookType）
  int getBookType() {
    switch (bookSourceType) {
      case 1:
        return 32; // audio
      case 2:
        return 64; // image
      case 3:
        return 128; // webFile
      default:
        return 8; // text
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
        getContentRule() == source.getContentRule();
  }

  /// 辅助方法：比较两个字符串，将空字符串和 null 视为相等
  bool _equalStrings(String? a, String? b) {
    return a == b || ((a == null || a.isEmpty) && (b == null || b.isEmpty));
  }
}

/// 搜索规则
@JsonSerializable()
class SearchRule {
  @JsonKey(name: 'book_list')
  String? bookList;

  @JsonKey(name: 'name')
  String? name;

  @JsonKey(name: 'author')
  String? author;

  @JsonKey(name: 'intro')
  String? intro;

  @JsonKey(name: 'kind')
  String? kind;

  @JsonKey(name: 'book_url')
  String? bookUrl;

  @JsonKey(name: 'cover_url')
  String? coverUrl;

  @JsonKey(name: 'word_count')
  String? wordCount;

  @JsonKey(name: 'latest_chapter')
  String? latestChapter;

  @JsonKey(name: 'check_key_word')
  String? checkKeyWord;

  SearchRule({
    this.bookList,
    this.name,
    this.author,
    this.intro,
    this.kind,
    this.bookUrl,
    this.coverUrl,
    this.wordCount,
    this.latestChapter,
    this.checkKeyWord,
  });

  factory SearchRule.fromJson(Map<String, dynamic> json) =>
      _$SearchRuleFromJson(json);
  Map<String, dynamic> toJson() => _$SearchRuleToJson(this);
}

/// 发现规则
@JsonSerializable()
class ExploreRule {
  @JsonKey(name: 'book_list')
  String? bookList;

  @JsonKey(name: 'name')
  String? name;

  @JsonKey(name: 'author')
  String? author;

  @JsonKey(name: 'intro')
  String? intro;

  @JsonKey(name: 'kind')
  String? kind;

  @JsonKey(name: 'book_url')
  String? bookUrl;

  @JsonKey(name: 'cover_url')
  String? coverUrl;

  @JsonKey(name: 'word_count')
  String? wordCount;

  @JsonKey(name: 'latest_chapter')
  String? latestChapter;

  ExploreRule({
    this.bookList,
    this.name,
    this.author,
    this.intro,
    this.kind,
    this.bookUrl,
    this.coverUrl,
    this.wordCount,
    this.latestChapter,
  });

  factory ExploreRule.fromJson(Map<String, dynamic> json) =>
      _$ExploreRuleFromJson(json);
  Map<String, dynamic> toJson() => _$ExploreRuleToJson(this);
}

/// 书籍信息规则
@JsonSerializable()
class BookInfoRule {
  @JsonKey(name: 'init')
  String? init;

  @JsonKey(name: 'name')
  String? name;

  @JsonKey(name: 'author')
  String? author;

  @JsonKey(name: 'intro')
  String? intro;

  @JsonKey(name: 'kind')
  String? kind;

  @JsonKey(name: 'last_chapter')
  String? lastChapter;

  @JsonKey(name: 'cover_url')
  String? coverUrl;

  @JsonKey(name: 'toc_url')
  String? tocUrl;

  @JsonKey(name: 'word_count')
  String? wordCount;

  @JsonKey(name: 'can_re_name')
  String? canReName;

  @JsonKey(name: 'download_urls')
  String? downloadUrls;

  BookInfoRule({
    this.init,
    this.name,
    this.author,
    this.intro,
    this.kind,
    this.lastChapter,
    this.coverUrl,
    this.tocUrl,
    this.wordCount,
    this.canReName,
    this.downloadUrls,
  });

  factory BookInfoRule.fromJson(Map<String, dynamic> json) =>
      _$BookInfoRuleFromJson(json);
  Map<String, dynamic> toJson() => _$BookInfoRuleToJson(this);
}

/// 内容规则
@JsonSerializable()
class ContentRule {
  @JsonKey(name: 'content')
  String? content;

  @JsonKey(name: 'title')
  String? title;

  @JsonKey(name: 'next_content_url')
  String? nextContentUrl;

  @JsonKey(name: 'web_js')
  String? webJs;

  @JsonKey(name: 'source_regex')
  String? sourceRegex;

  @JsonKey(name: 'replace_regex')
  String? replaceRegex;

  @JsonKey(name: 'image_style')
  String? imageStyle;

  @JsonKey(name: 'image_decode')
  String? imageDecode;

  @JsonKey(name: 'pay_action')
  String? payAction;

  ContentRule({
    this.content,
    this.title,
    this.nextContentUrl,
    this.webJs,
    this.sourceRegex,
    this.replaceRegex,
    this.imageStyle,
    this.imageDecode,
    this.payAction,
  });

  factory ContentRule.fromJson(Map<String, dynamic> json) =>
      _$ContentRuleFromJson(json);
  Map<String, dynamic> toJson() => _$ContentRuleToJson(this);
}

/// 段评规则
@JsonSerializable()
class ReviewRule {
  @JsonKey(name: 'review_url')
  String? reviewUrl;

  @JsonKey(name: 'avatar_rule')
  String? avatarRule;

  @JsonKey(name: 'content_rule')
  String? contentRule;

  ReviewRule({this.reviewUrl, this.avatarRule, this.contentRule});

  factory ReviewRule.fromJson(Map<String, dynamic> json) =>
      _$ReviewRuleFromJson(json);
  Map<String, dynamic> toJson() => _$ReviewRuleToJson(this);
}
