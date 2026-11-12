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
  mainJs: json['main_js'] as String?,
  eventListener: json['event_listener'] as bool? ?? false,
  customButton: json['custom_button'] as bool? ?? false,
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
      'main_js': instance.mainJs,
      'event_listener': instance.eventListener,
      'custom_button': instance.customButton,
    };
