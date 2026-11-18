// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'book_source_part.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

BookSourcePart _$BookSourcePartFromJson(Map<String, dynamic> json) =>
    BookSourcePart(
      bookSourceUrl: json['book_source_url'] as String? ?? '',
      bookSourceName: json['book_source_name'] as String? ?? '',
      bookSourceGroup: json['book_source_group'] as String?,
      customOrder: (json['custom_order'] as num?)?.toInt() ?? 0,
      enabled: json['enabled'] as bool? ?? true,
      enabledExplore: json['enabled_explore'] as bool? ?? true,
      hasLoginUrl: json['has_login_url'] as bool? ?? false,
      lastUpdateTime: (json['last_update_time'] as num?)?.toInt() ?? 0,
      respondTime: (json['respond_time'] as num?)?.toInt() ?? 180000,
      weight: (json['weight'] as num?)?.toInt() ?? 0,
      hasExploreUrl: json['has_explore_url'] as bool? ?? false,
      hasJs: json['has_js'] as bool? ?? false,
      eventListener: json['event_listener'] as bool? ?? false,
      bookSourceType: (json['book_source_type'] as num?)?.toInt() ?? 0,
      checkStatus: json['check_status'] as String? ?? 'NEEDS_CHECK',
      checkRevision: json['check_revision'] as String? ?? '',
      sourceRevision: json['source_revision'] as String? ?? '',
      checkedAt: (json['checked_at'] as num?)?.toInt() ?? 0,
      checkDetail: json['check_detail'] as String? ?? '',
    );

Map<String, dynamic> _$BookSourcePartToJson(BookSourcePart instance) =>
    <String, dynamic>{
      'book_source_url': instance.bookSourceUrl,
      'book_source_name': instance.bookSourceName,
      'book_source_group': instance.bookSourceGroup,
      'custom_order': instance.customOrder,
      'enabled': instance.enabled,
      'enabled_explore': instance.enabledExplore,
      'has_login_url': instance.hasLoginUrl,
      'last_update_time': instance.lastUpdateTime,
      'respond_time': instance.respondTime,
      'weight': instance.weight,
      'has_explore_url': instance.hasExploreUrl,
      'has_js': instance.hasJs,
      'event_listener': instance.eventListener,
      'book_source_type': instance.bookSourceType,
      'check_status': instance.checkStatus,
      'check_revision': instance.checkRevision,
      'source_revision': instance.sourceRevision,
      'checked_at': instance.checkedAt,
      'check_detail': instance.checkDetail,
    };
