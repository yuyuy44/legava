/// 评论解析规则
/// 
/// 对应原项目: data/entities/rule/ReviewRule.kt
library;

import 'package:json_annotation/json_annotation.dart';

part 'review_rule.g.dart';

/// 段评规则
@JsonSerializable()
class ReviewRule {
  /// 段评URL
  @JsonKey(name: 'reviewUrl')
  String? reviewUrl;

  /// 段评发布者头像
  @JsonKey(name: 'avatarRule')
  String? avatarRule;

  /// 段评内容
  @JsonKey(name: 'contentRule')
  String? contentRule;

  /// 段评发布时间
  @JsonKey(name: 'postTimeRule')
  String? postTimeRule;

  /// 获取段评回复URL
  @JsonKey(name: 'reviewQuoteUrl')
  String? reviewQuoteUrl;

  /// 点赞URL（后续功能）
  @JsonKey(name: 'voteUpUrl')
  String? voteUpUrl;

  /// 点踩URL（后续功能）
  @JsonKey(name: 'voteDownUrl')
  String? voteDownUrl;

  /// 发送回复URL（后续功能）
  @JsonKey(name: 'postReviewUrl')
  String? postReviewUrl;

  /// 发送回复段评URL（后续功能）
  @JsonKey(name: 'postQuoteUrl')
  String? postQuoteUrl;

  /// 删除段评URL（后续功能）
  @JsonKey(name: 'deleteUrl')
  String? deleteUrl;

  /// 是否启用段评（对应原项目 enabled，默认 false）
  @JsonKey(name: 'enabled')
  bool enabled;

  /// 段评统计URL（对应原项目 reviewSummaryUrl）
  @JsonKey(name: 'reviewSummaryUrl')
  String? reviewSummaryUrl;

  /// 统计列表规则（对应原项目 summaryListRule）
  @JsonKey(name: 'summaryListRule')
  String? summaryListRule;

  /// 统计段落序号规则（对应原项目 summaryParagraphIndexRule）
  @JsonKey(name: 'summaryParagraphIndexRule')
  String? summaryParagraphIndexRule;

  /// 统计段落数据规则（对应原项目 summaryParagraphDataRule）
  @JsonKey(name: 'summaryParagraphDataRule')
  String? summaryParagraphDataRule;

  /// 统计数量规则（对应原项目 summaryCountRule）
  @JsonKey(name: 'summaryCountRule')
  String? summaryCountRule;

  /// 段评详情URL（对应原项目 reviewDetailUrl）
  @JsonKey(name: 'reviewDetailUrl')
  String? reviewDetailUrl;

  /// 段评详情下一页URL规则（对应原项目 reviewDetailNextPageUrl）
  @JsonKey(name: 'reviewDetailNextPageUrl')
  String? reviewDetailNextPageUrl;

  /// 详情列表规则（对应原项目 detailListRule）
  @JsonKey(name: 'detailListRule')
  String? detailListRule;

  /// 详情ID规则（对应原项目 detailIdRule）
  @JsonKey(name: 'detailIdRule')
  String? detailIdRule;

  /// 详情头像规则（对应原项目 detailAvatarRule）
  @JsonKey(name: 'detailAvatarRule')
  String? detailAvatarRule;

  /// 详情昵称规则（对应原项目 detailNameRule）
  @JsonKey(name: 'detailNameRule')
  String? detailNameRule;

  /// 详情徽章规则（对应原项目 detailBadgeRule）
  @JsonKey(name: 'detailBadgeRule')
  String? detailBadgeRule;

  /// 详情内容规则（对应原项目 detailContentRule）
  @JsonKey(name: 'detailContentRule')
  String? detailContentRule;

  /// 回复列表规则（对应原项目 replyListRule）
  @JsonKey(name: 'replyListRule')
  String? replyListRule;

  /// 回复ID规则（对应原项目 replyIdRule）
  @JsonKey(name: 'replyIdRule')
  String? replyIdRule;

  /// 回复头像规则（对应原项目 replyAvatarRule）
  @JsonKey(name: 'replyAvatarRule')
  String? replyAvatarRule;

  /// 回复昵称规则（对应原项目 replyNameRule）
  @JsonKey(name: 'replyNameRule')
  String? replyNameRule;

  /// 回复徽章规则（对应原项目 replyBadgeRule）
  @JsonKey(name: 'replyBadgeRule')
  String? replyBadgeRule;

  /// 回复内容规则（对应原项目 replyContentRule）
  @JsonKey(name: 'replyContentRule')
  String? replyContentRule;

  ReviewRule({
    this.reviewUrl,
    this.avatarRule,
    this.contentRule,
    this.postTimeRule,
    this.reviewQuoteUrl,
    this.voteUpUrl,
    this.voteDownUrl,
    this.postReviewUrl,
    this.postQuoteUrl,
    this.deleteUrl,
    this.enabled = false,
    this.reviewSummaryUrl,
    this.summaryListRule,
    this.summaryParagraphIndexRule,
    this.summaryParagraphDataRule,
    this.summaryCountRule,
    this.reviewDetailUrl,
    this.reviewDetailNextPageUrl,
    this.detailListRule,
    this.detailIdRule,
    this.detailAvatarRule,
    this.detailNameRule,
    this.detailBadgeRule,
    this.detailContentRule,
    this.replyListRule,
    this.replyIdRule,
    this.replyAvatarRule,
    this.replyNameRule,
    this.replyBadgeRule,
    this.replyContentRule,
  });

  factory ReviewRule.fromJson(Map<String, dynamic> json) =>
      _$ReviewRuleFromJson(json);

  Map<String, dynamic> toJson() => _$ReviewRuleToJson(this);

  ReviewRule copyWith({
    String? reviewUrl,
    String? avatarRule,
    String? contentRule,
    String? postTimeRule,
    String? reviewQuoteUrl,
    String? voteUpUrl,
    String? voteDownUrl,
    String? postReviewUrl,
    String? postQuoteUrl,
    String? deleteUrl,
    bool? enabled,
    String? reviewSummaryUrl,
    String? summaryListRule,
    String? summaryParagraphIndexRule,
    String? summaryParagraphDataRule,
    String? summaryCountRule,
    String? reviewDetailUrl,
    String? reviewDetailNextPageUrl,
    String? detailListRule,
    String? detailIdRule,
    String? detailAvatarRule,
    String? detailNameRule,
    String? detailBadgeRule,
    String? detailContentRule,
    String? replyListRule,
    String? replyIdRule,
    String? replyAvatarRule,
    String? replyNameRule,
    String? replyBadgeRule,
    String? replyContentRule,
  }) {
    return ReviewRule(
      reviewUrl: reviewUrl ?? this.reviewUrl,
      avatarRule: avatarRule ?? this.avatarRule,
      contentRule: contentRule ?? this.contentRule,
      postTimeRule: postTimeRule ?? this.postTimeRule,
      reviewQuoteUrl: reviewQuoteUrl ?? this.reviewQuoteUrl,
      voteUpUrl: voteUpUrl ?? this.voteUpUrl,
      voteDownUrl: voteDownUrl ?? this.voteDownUrl,
      postReviewUrl: postReviewUrl ?? this.postReviewUrl,
      postQuoteUrl: postQuoteUrl ?? this.postQuoteUrl,
      deleteUrl: deleteUrl ?? this.deleteUrl,
      enabled: enabled ?? this.enabled,
      reviewSummaryUrl: reviewSummaryUrl ?? this.reviewSummaryUrl,
      summaryListRule: summaryListRule ?? this.summaryListRule,
      summaryParagraphIndexRule:
          summaryParagraphIndexRule ?? this.summaryParagraphIndexRule,
      summaryParagraphDataRule:
          summaryParagraphDataRule ?? this.summaryParagraphDataRule,
      summaryCountRule: summaryCountRule ?? this.summaryCountRule,
      reviewDetailUrl: reviewDetailUrl ?? this.reviewDetailUrl,
      reviewDetailNextPageUrl:
          reviewDetailNextPageUrl ?? this.reviewDetailNextPageUrl,
      detailListRule: detailListRule ?? this.detailListRule,
      detailIdRule: detailIdRule ?? this.detailIdRule,
      detailAvatarRule: detailAvatarRule ?? this.detailAvatarRule,
      detailNameRule: detailNameRule ?? this.detailNameRule,
      detailBadgeRule: detailBadgeRule ?? this.detailBadgeRule,
      detailContentRule: detailContentRule ?? this.detailContentRule,
      replyListRule: replyListRule ?? this.replyListRule,
      replyIdRule: replyIdRule ?? this.replyIdRule,
      replyAvatarRule: replyAvatarRule ?? this.replyAvatarRule,
      replyNameRule: replyNameRule ?? this.replyNameRule,
      replyBadgeRule: replyBadgeRule ?? this.replyBadgeRule,
      replyContentRule: replyContentRule ?? this.replyContentRule,
    );
  }

  @override
  String toString() {
    return 'ReviewRule(reviewUrl: $reviewUrl, contentRule: $contentRule)';
  }

  /// 统计URL是否可用（对应原项目 configuredSummaryUrl）
  ///
  /// 启用且统计列表/段落序号/数量规则均非空时返回统计URL，否则返回 null。
  String? configuredSummaryUrl() {
    final listRule = summaryListRule?.trim() ?? '';
    final indexRule = summaryParagraphIndexRule?.trim() ?? '';
    final countRule = summaryCountRule?.trim() ?? '';
    if (!enabled || listRule.isEmpty || indexRule.isEmpty || countRule.isEmpty) {
      return null;
    }
    final url = reviewSummaryUrl?.trim() ?? '';
    return url.isEmpty ? null : url;
  }

  /// 结构相等性比较（对应原项目 Kotlin data class 自动生成的 equals）
  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ReviewRule &&
        other.reviewUrl == reviewUrl &&
        other.avatarRule == avatarRule &&
        other.contentRule == contentRule &&
        other.postTimeRule == postTimeRule &&
        other.reviewQuoteUrl == reviewQuoteUrl &&
        other.voteUpUrl == voteUpUrl &&
        other.voteDownUrl == voteDownUrl &&
        other.postReviewUrl == postReviewUrl &&
        other.postQuoteUrl == postQuoteUrl &&
        other.deleteUrl == deleteUrl &&
        other.enabled == enabled &&
        other.reviewSummaryUrl == reviewSummaryUrl &&
        other.summaryListRule == summaryListRule &&
        other.summaryParagraphIndexRule == summaryParagraphIndexRule &&
        other.summaryParagraphDataRule == summaryParagraphDataRule &&
        other.summaryCountRule == summaryCountRule &&
        other.reviewDetailUrl == reviewDetailUrl &&
        other.reviewDetailNextPageUrl == reviewDetailNextPageUrl &&
        other.detailListRule == detailListRule &&
        other.detailIdRule == detailIdRule &&
        other.detailAvatarRule == detailAvatarRule &&
        other.detailNameRule == detailNameRule &&
        other.detailBadgeRule == detailBadgeRule &&
        other.detailContentRule == detailContentRule &&
        other.replyListRule == replyListRule &&
        other.replyIdRule == replyIdRule &&
        other.replyAvatarRule == replyAvatarRule &&
        other.replyNameRule == replyNameRule &&
        other.replyBadgeRule == replyBadgeRule &&
        other.replyContentRule == replyContentRule;
  }

  @override
  int get hashCode => Object.hashAll([
        reviewUrl,
        avatarRule,
        contentRule,
        postTimeRule,
        reviewQuoteUrl,
        voteUpUrl,
        voteDownUrl,
        postReviewUrl,
        postQuoteUrl,
        deleteUrl,
        enabled,
        reviewSummaryUrl,
        summaryListRule,
        summaryParagraphIndexRule,
        summaryParagraphDataRule,
        summaryCountRule,
        reviewDetailUrl,
        reviewDetailNextPageUrl,
        detailListRule,
        detailIdRule,
        detailAvatarRule,
        detailNameRule,
        detailBadgeRule,
        detailContentRule,
        replyListRule,
        replyIdRule,
        replyAvatarRule,
        replyNameRule,
        replyBadgeRule,
        replyContentRule,
      ]);
}
