// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'rss_article.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

RssArticle _$RssArticleFromJson(Map<String, dynamic> json) => RssArticle(
  origin: json['origin'] as String? ?? '',
  sort: json['sort'] as String? ?? '',
  title: json['title'] as String? ?? '',
  order: (json['order'] as num?)?.toInt() ?? 0,
  link: json['link'] as String? ?? '',
  pubDate: json['pub_date'] as String?,
  description: json['description'] as String?,
  content: json['content'] as String?,
  image: json['image'] as String?,
  type: (json['type'] as num?)?.toInt() ?? 0,
  group: json['group'] as String? ?? '默认分组',
  read: json['read'] as bool? ?? false,
  durPos: (json['dur_pos'] as num?)?.toInt() ?? 0,
  variable: json['variable'] as String?,
);

Map<String, dynamic> _$RssArticleToJson(RssArticle instance) =>
    <String, dynamic>{
      'origin': instance.origin,
      'sort': instance.sort,
      'title': instance.title,
      'order': instance.order,
      'link': instance.link,
      'pub_date': instance.pubDate,
      'description': instance.description,
      'content': instance.content,
      'image': instance.image,
      'type': instance.type,
      'group': instance.group,
      'read': instance.read,
      'dur_pos': instance.durPos,
      'variable': instance.variable,
    };
