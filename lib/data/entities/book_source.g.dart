// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'book_source.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

BookSource _$BookSourceFromJson(Map<String, dynamic> json) => BookSource(
  bookSourceUrl: json['book_source_url'] as String? ?? '',
  bookSourceName: json['book_source_name'] as String? ?? '',
  bookSourceGroup: json['book_source_group'] as String?,
  bookSourceType: (json['book_source_type'] as num?)?.toInt() ?? 0,
  bookUrlPattern: json['book_url_pattern'] as String?,
  customOrder: (json['custom_order'] as num?)?.toInt() ?? 0,
  enabled: json['enabled'] as bool? ?? true,
  enabledExplore: json['enabled_explore'] as bool? ?? true,
  jsLib: json['js_lib'] as String?,
  enabledCookieJar: json['enabled_cookie_jar'] as bool? ?? true,
  concurrentRate: json['concurrent_rate'] as String?,
  header: json['header'] as String?,
  loginUrl: json['login_url'] as String?,
  loginUi: json['login_ui'] as String?,
  loginCheckJs: json['login_check_js'] as String?,
  coverDecodeJs: json['cover_decode_js'] as String?,
  bookSourceComment: json['book_source_comment'] as String?,
  variableComment: json['variable_comment'] as String?,
  lastUpdateTime: (json['last_update_time'] as num?)?.toInt() ?? 0,
  respondTime: (json['respond_time'] as num?)?.toInt() ?? 180000,
  weight: (json['weight'] as num?)?.toInt() ?? 0,
  exploreUrl: json['explore_url'] as String?,
  exploreScreen: json['explore_screen'] as String?,
  ruleExplore: json['rule_explore'] == null
      ? null
      : ExploreRule.fromJson(json['rule_explore'] as Map<String, dynamic>),
  searchUrl: json['search_url'] as String?,
  ruleSearch: json['rule_search'] == null
      ? null
      : SearchRule.fromJson(json['rule_search'] as Map<String, dynamic>),
  ruleBookInfo: json['rule_book_info'] == null
      ? null
      : BookInfoRule.fromJson(json['rule_book_info'] as Map<String, dynamic>),
  ruleToc: json['rule_toc'] == null
      ? null
      : TocRule.fromJson(json['rule_toc'] as Map<String, dynamic>),
  ruleContent: json['rule_content'] == null
      ? null
      : ContentRule.fromJson(json['rule_content'] as Map<String, dynamic>),
  ruleReview: json['rule_review'] == null
      ? null
      : ReviewRule.fromJson(json['rule_review'] as Map<String, dynamic>),
)..source = json['source'];

Map<String, dynamic> _$BookSourceToJson(BookSource instance) =>
    <String, dynamic>{
      'source': instance.source,
      'book_source_url': instance.bookSourceUrl,
      'book_source_name': instance.bookSourceName,
      'book_source_group': instance.bookSourceGroup,
      'book_source_type': instance.bookSourceType,
      'book_url_pattern': instance.bookUrlPattern,
      'custom_order': instance.customOrder,
      'enabled': instance.enabled,
      'enabled_explore': instance.enabledExplore,
      'js_lib': instance.jsLib,
      'enabled_cookie_jar': instance.enabledCookieJar,
      'concurrent_rate': instance.concurrentRate,
      'header': instance.header,
      'login_url': instance.loginUrl,
      'login_ui': instance.loginUi,
      'login_check_js': instance.loginCheckJs,
      'cover_decode_js': instance.coverDecodeJs,
      'book_source_comment': instance.bookSourceComment,
      'variable_comment': instance.variableComment,
      'last_update_time': instance.lastUpdateTime,
      'respond_time': instance.respondTime,
      'weight': instance.weight,
      'explore_url': instance.exploreUrl,
      'explore_screen': instance.exploreScreen,
      'rule_explore': instance.ruleExplore,
      'search_url': instance.searchUrl,
      'rule_search': instance.ruleSearch,
      'rule_book_info': instance.ruleBookInfo,
      'rule_toc': instance.ruleToc,
      'rule_content': instance.ruleContent,
      'rule_review': instance.ruleReview,
    };

SearchRule _$SearchRuleFromJson(Map<String, dynamic> json) => SearchRule(
  bookList: json['book_list'] as String?,
  name: json['name'] as String?,
  author: json['author'] as String?,
  intro: json['intro'] as String?,
  kind: json['kind'] as String?,
  bookUrl: json['book_url'] as String?,
  coverUrl: json['cover_url'] as String?,
  wordCount: json['word_count'] as String?,
  latestChapter: json['latest_chapter'] as String?,
  checkKeyWord: json['check_key_word'] as String?,
);

Map<String, dynamic> _$SearchRuleToJson(SearchRule instance) =>
    <String, dynamic>{
      'book_list': instance.bookList,
      'name': instance.name,
      'author': instance.author,
      'intro': instance.intro,
      'kind': instance.kind,
      'book_url': instance.bookUrl,
      'cover_url': instance.coverUrl,
      'word_count': instance.wordCount,
      'latest_chapter': instance.latestChapter,
      'check_key_word': instance.checkKeyWord,
    };

ExploreRule _$ExploreRuleFromJson(Map<String, dynamic> json) => ExploreRule(
  bookList: json['book_list'] as String?,
  name: json['name'] as String?,
  author: json['author'] as String?,
  intro: json['intro'] as String?,
  kind: json['kind'] as String?,
  bookUrl: json['book_url'] as String?,
  coverUrl: json['cover_url'] as String?,
  wordCount: json['word_count'] as String?,
  latestChapter: json['latest_chapter'] as String?,
);

Map<String, dynamic> _$ExploreRuleToJson(ExploreRule instance) =>
    <String, dynamic>{
      'book_list': instance.bookList,
      'name': instance.name,
      'author': instance.author,
      'intro': instance.intro,
      'kind': instance.kind,
      'book_url': instance.bookUrl,
      'cover_url': instance.coverUrl,
      'word_count': instance.wordCount,
      'latest_chapter': instance.latestChapter,
    };

BookInfoRule _$BookInfoRuleFromJson(Map<String, dynamic> json) => BookInfoRule(
  init: json['init'] as String?,
  name: json['name'] as String?,
  author: json['author'] as String?,
  intro: json['intro'] as String?,
  kind: json['kind'] as String?,
  lastChapter: json['last_chapter'] as String?,
  coverUrl: json['cover_url'] as String?,
  tocUrl: json['toc_url'] as String?,
  wordCount: json['word_count'] as String?,
  canReName: json['can_re_name'] as String?,
  downloadUrls: json['download_urls'] as String?,
);

Map<String, dynamic> _$BookInfoRuleToJson(BookInfoRule instance) =>
    <String, dynamic>{
      'init': instance.init,
      'name': instance.name,
      'author': instance.author,
      'intro': instance.intro,
      'kind': instance.kind,
      'last_chapter': instance.lastChapter,
      'cover_url': instance.coverUrl,
      'toc_url': instance.tocUrl,
      'word_count': instance.wordCount,
      'can_re_name': instance.canReName,
      'download_urls': instance.downloadUrls,
    };

ContentRule _$ContentRuleFromJson(Map<String, dynamic> json) => ContentRule(
  content: json['content'] as String?,
  title: json['title'] as String?,
  nextContentUrl: json['next_content_url'] as String?,
  webJs: json['web_js'] as String?,
  sourceRegex: json['source_regex'] as String?,
  replaceRegex: json['replace_regex'] as String?,
  imageStyle: json['image_style'] as String?,
  imageDecode: json['image_decode'] as String?,
  payAction: json['pay_action'] as String?,
);

Map<String, dynamic> _$ContentRuleToJson(ContentRule instance) =>
    <String, dynamic>{
      'content': instance.content,
      'title': instance.title,
      'next_content_url': instance.nextContentUrl,
      'web_js': instance.webJs,
      'source_regex': instance.sourceRegex,
      'replace_regex': instance.replaceRegex,
      'image_style': instance.imageStyle,
      'image_decode': instance.imageDecode,
      'pay_action': instance.payAction,
    };

ReviewRule _$ReviewRuleFromJson(Map<String, dynamic> json) => ReviewRule(
  reviewUrl: json['review_url'] as String?,
  avatarRule: json['avatar_rule'] as String?,
  contentRule: json['content_rule'] as String?,
);

Map<String, dynamic> _$ReviewRuleToJson(ReviewRule instance) =>
    <String, dynamic>{
      'review_url': instance.reviewUrl,
      'avatar_rule': instance.avatarRule,
      'content_rule': instance.contentRule,
    };
