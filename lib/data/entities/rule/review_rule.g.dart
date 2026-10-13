// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'review_rule.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ReviewRule _$ReviewRuleFromJson(Map<String, dynamic> json) => ReviewRule(
  reviewUrl: json['reviewUrl'] as String?,
  avatarRule: json['avatarRule'] as String?,
  contentRule: json['contentRule'] as String?,
  postTimeRule: json['postTimeRule'] as String?,
  reviewQuoteUrl: json['reviewQuoteUrl'] as String?,
  voteUpUrl: json['voteUpUrl'] as String?,
  voteDownUrl: json['voteDownUrl'] as String?,
  postReviewUrl: json['postReviewUrl'] as String?,
  postQuoteUrl: json['postQuoteUrl'] as String?,
  deleteUrl: json['deleteUrl'] as String?,
  enabled: json['enabled'] as bool? ?? false,
  reviewSummaryUrl: json['reviewSummaryUrl'] as String?,
  summaryListRule: json['summaryListRule'] as String?,
  summaryParagraphIndexRule: json['summaryParagraphIndexRule'] as String?,
  summaryParagraphDataRule: json['summaryParagraphDataRule'] as String?,
  summaryCountRule: json['summaryCountRule'] as String?,
  reviewDetailUrl: json['reviewDetailUrl'] as String?,
  reviewDetailNextPageUrl: json['reviewDetailNextPageUrl'] as String?,
  detailListRule: json['detailListRule'] as String?,
  detailIdRule: json['detailIdRule'] as String?,
  detailAvatarRule: json['detailAvatarRule'] as String?,
  detailNameRule: json['detailNameRule'] as String?,
  detailBadgeRule: json['detailBadgeRule'] as String?,
  detailContentRule: json['detailContentRule'] as String?,
  replyListRule: json['replyListRule'] as String?,
  replyIdRule: json['replyIdRule'] as String?,
  replyAvatarRule: json['replyAvatarRule'] as String?,
  replyNameRule: json['replyNameRule'] as String?,
  replyBadgeRule: json['replyBadgeRule'] as String?,
  replyContentRule: json['replyContentRule'] as String?,
);

Map<String, dynamic> _$ReviewRuleToJson(ReviewRule instance) =>
    <String, dynamic>{
      'reviewUrl': instance.reviewUrl,
      'avatarRule': instance.avatarRule,
      'contentRule': instance.contentRule,
      'postTimeRule': instance.postTimeRule,
      'reviewQuoteUrl': instance.reviewQuoteUrl,
      'voteUpUrl': instance.voteUpUrl,
      'voteDownUrl': instance.voteDownUrl,
      'postReviewUrl': instance.postReviewUrl,
      'postQuoteUrl': instance.postQuoteUrl,
      'deleteUrl': instance.deleteUrl,
      'enabled': instance.enabled,
      'reviewSummaryUrl': instance.reviewSummaryUrl,
      'summaryListRule': instance.summaryListRule,
      'summaryParagraphIndexRule': instance.summaryParagraphIndexRule,
      'summaryParagraphDataRule': instance.summaryParagraphDataRule,
      'summaryCountRule': instance.summaryCountRule,
      'reviewDetailUrl': instance.reviewDetailUrl,
      'reviewDetailNextPageUrl': instance.reviewDetailNextPageUrl,
      'detailListRule': instance.detailListRule,
      'detailIdRule': instance.detailIdRule,
      'detailAvatarRule': instance.detailAvatarRule,
      'detailNameRule': instance.detailNameRule,
      'detailBadgeRule': instance.detailBadgeRule,
      'detailContentRule': instance.detailContentRule,
      'replyListRule': instance.replyListRule,
      'replyIdRule': instance.replyIdRule,
      'replyAvatarRule': instance.replyAvatarRule,
      'replyNameRule': instance.replyNameRule,
      'replyBadgeRule': instance.replyBadgeRule,
      'replyContentRule': instance.replyContentRule,
    };
