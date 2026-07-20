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
    );
  }
  
  @override
  String toString() {
    return 'ReviewRule(reviewUrl: $reviewUrl, contentRule: $contentRule)';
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
        other.deleteUrl == deleteUrl;
  }

  @override
  int get hashCode => Object.hash(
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
      );
}
