// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'book.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Book _$BookFromJson(Map<String, dynamic> json) =>
    Book(
        bookUrl: json['book_url'] as String? ?? '',
        tocUrl: json['toc_url'] as String? ?? '',
        origin: json['origin'] as String? ?? 'loc_book',
        originName: json['origin_name'] as String? ?? '',
        name: json['name'] as String? ?? '',
        author: json['author'] as String? ?? '',
        kind: json['kind'] as String?,
        customTag: json['custom_tag'] as String?,
        coverUrl: json['cover_url'] as String?,
        customCoverUrl: json['custom_cover_url'] as String?,
        intro: json['intro'] as String?,
        customIntro: json['custom_intro'] as String?,
        charset: json['charset'] as String?,
        type: (json['type'] as num?)?.toInt() ?? 0,
        group: (json['group'] as num?)?.toInt() ?? 0,
        latestChapterTitle: json['latest_chapter_title'] as String?,
        latestChapterTime: (json['latest_chapter_time'] as num?)?.toInt() ?? 0,
        lastCheckTime: (json['last_check_time'] as num?)?.toInt() ?? 0,
        lastCheckCount: (json['last_check_count'] as num?)?.toInt() ?? 0,
        totalChapterNum: (json['total_chapter_num'] as num?)?.toInt() ?? 0,
        durChapterTitle: json['dur_chapter_title'] as String?,
        durChapterIndex: (json['dur_chapter_index'] as num?)?.toInt() ?? 0,
        durChapterPos: (json['dur_chapter_pos'] as num?)?.toInt() ?? 0,
        durChapterTime: (json['dur_chapter_time'] as num?)?.toInt() ?? 0,
        wordCount: json['word_count'] as String?,
        canUpdate: json['can_update'] as bool? ?? true,
        order: (json['order'] as num?)?.toInt() ?? 0,
        originOrder: (json['origin_order'] as num?)?.toInt() ?? 0,
        variable: json['variable'] as String?,
        readConfig: json['read_config'] == null
            ? null
            : ReadConfig.fromJson(json['read_config'] as Map<String, dynamic>),
        syncTime: (json['sync_time'] as num?)?.toInt() ?? 0,
        persistedCoverUrl: json['persisted_cover_url'] as String?,
        durVolumeIndex: (json['dur_volume_index'] as num?)?.toInt() ?? 0,
        chapterInVolumeIndex:
            (json['chapter_in_volume_index'] as num?)?.toInt() ?? 0,
        downloadUrls: (json['download_urls'] as List<dynamic>?)
            ?.map((e) => e as String)
            .toList(),
      )
      ..infoHtml = json['infoHtml'] as String?
      ..tocHtml = json['tocHtml'] as String?;

Map<String, dynamic> _$BookToJson(Book instance) => <String, dynamic>{
  'book_url': instance.bookUrl,
  'toc_url': instance.tocUrl,
  'origin': instance.origin,
  'origin_name': instance.originName,
  'name': instance.name,
  'author': instance.author,
  'kind': instance.kind,
  'custom_tag': instance.customTag,
  'cover_url': instance.coverUrl,
  'custom_cover_url': instance.customCoverUrl,
  'intro': instance.intro,
  'custom_intro': instance.customIntro,
  'charset': instance.charset,
  'type': instance.type,
  'group': instance.group,
  'latest_chapter_title': instance.latestChapterTitle,
  'latest_chapter_time': instance.latestChapterTime,
  'last_check_time': instance.lastCheckTime,
  'last_check_count': instance.lastCheckCount,
  'total_chapter_num': instance.totalChapterNum,
  'dur_chapter_title': instance.durChapterTitle,
  'dur_chapter_index': instance.durChapterIndex,
  'dur_chapter_pos': instance.durChapterPos,
  'dur_chapter_time': instance.durChapterTime,
  'word_count': instance.wordCount,
  'can_update': instance.canUpdate,
  'order': instance.order,
  'origin_order': instance.originOrder,
  'variable': instance.variable,
  'read_config': instance.readConfig,
  'sync_time': instance.syncTime,
  'persisted_cover_url': instance.persistedCoverUrl,
  'dur_volume_index': instance.durVolumeIndex,
  'chapter_in_volume_index': instance.chapterInVolumeIndex,
  'infoHtml': instance.infoHtml,
  'tocHtml': instance.tocHtml,
  'download_urls': instance.downloadUrls,
};

ReadConfig _$ReadConfigFromJson(Map<String, dynamic> json) => ReadConfig(
  reverseToc: json['reverse_toc'] as bool? ?? false,
  reverseTocDisplay: json['reverse_toc_display'] as bool? ?? false,
  tocExpanded: json['toc_expanded'] as bool? ?? true,
  playMode: (json['play_mode'] as num?)?.toInt() ?? 0,
  playSpeed: (json['play_speed'] as num?)?.toDouble() ?? 1.0,
  pageAnim: (json['page_anim'] as num?)?.toInt(),
  reSegment: json['re_segment'] as bool? ?? false,
  imageStyle: json['image_style'] as String?,
  useReplaceRule: json['use_replace_rule'] as bool?,
  delTag: (json['del_tag'] as num?)?.toInt() ?? 0,
  ttsEngine: json['tts_engine'] as String?,
  splitLongChapter: json['split_long_chapter'] as bool? ?? true,
  readSimulating: json['read_simulating'] as bool? ?? false,
  startDate: json['start_date'] as String?,
  startChapter: (json['start_chapter'] as num?)?.toInt(),
  dailyChapters: (json['daily_chapters'] as num?)?.toInt() ?? 3,
  manualReplaceRuleIds:
      (json['manual_replace_rule_ids'] as List<dynamic>?)
          ?.map((e) => (e as num).toInt())
          .toList() ??
      [],
);

Map<String, dynamic> _$ReadConfigToJson(ReadConfig instance) =>
    <String, dynamic>{
      'reverse_toc': instance.reverseToc,
      'reverse_toc_display': instance.reverseTocDisplay,
      'toc_expanded': instance.tocExpanded,
      'play_mode': instance.playMode,
      'play_speed': instance.playSpeed,
      'page_anim': instance.pageAnim,
      're_segment': instance.reSegment,
      'image_style': instance.imageStyle,
      'use_replace_rule': instance.useReplaceRule,
      'del_tag': instance.delTag,
      'tts_engine': instance.ttsEngine,
      'split_long_chapter': instance.splitLongChapter,
      'read_simulating': instance.readSimulating,
      'start_date': instance.startDate,
      'start_chapter': instance.startChapter,
      'daily_chapters': instance.dailyChapters,
      'manual_replace_rule_ids': instance.manualReplaceRuleIds,
    };
