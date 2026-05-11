/// 目录解析规则
/// 
/// 对应原项目: data/entities/rule/TocRule.kt
library;

import 'package:json_annotation/json_annotation.dart';

part 'toc_rule.g.dart';

/// 目录规则
@JsonSerializable()
class TocRule {
  /// 更新前JS
  @JsonKey(name: 'preUpdateJs')
  final String? preUpdateJs;
  
  /// 章节列表规则
  @JsonKey(name: 'chapterList')
  final String? chapterList;
  
  /// 章节名称规则
  @JsonKey(name: 'chapterName')
  final String? chapterName;
  
  /// 章节URL规则
  @JsonKey(name: 'chapterUrl')
  final String? chapterUrl;
  
  /// 格式化JS
  @JsonKey(name: 'formatJs')
  final String? formatJs;
  
  /// 是否分卷
  @JsonKey(name: 'isVolume')
  final String? isVolume;
  
  /// 是否VIP
  @JsonKey(name: 'isVip')
  final String? isVip;
  
  /// 是否付费
  @JsonKey(name: 'isPay')
  final String? isPay;
  
  /// 更新时间规则
  @JsonKey(name: 'updateTime')
  final String? updateTime;
  
  /// 下一目录页URL
  @JsonKey(name: 'nextTocUrl')
  final String? nextTocUrl;
  
  const TocRule({
    this.preUpdateJs,
    this.chapterList,
    this.chapterName,
    this.chapterUrl,
    this.formatJs,
    this.isVolume,
    this.isVip,
    this.isPay,
    this.updateTime,
    this.nextTocUrl,
  });
  
  factory TocRule.fromJson(Map<String, dynamic> json) =>
      _$TocRuleFromJson(json);
  
  Map<String, dynamic> toJson() => _$TocRuleToJson(this);
  
  TocRule copyWith({
    String? preUpdateJs,
    String? chapterList,
    String? chapterName,
    String? chapterUrl,
    String? formatJs,
    String? isVolume,
    String? isVip,
    String? isPay,
    String? updateTime,
    String? nextTocUrl,
  }) {
    return TocRule(
      preUpdateJs: preUpdateJs ?? this.preUpdateJs,
      chapterList: chapterList ?? this.chapterList,
      chapterName: chapterName ?? this.chapterName,
      chapterUrl: chapterUrl ?? this.chapterUrl,
      formatJs: formatJs ?? this.formatJs,
      isVolume: isVolume ?? this.isVolume,
      isVip: isVip ?? this.isVip,
      isPay: isPay ?? this.isPay,
      updateTime: updateTime ?? this.updateTime,
      nextTocUrl: nextTocUrl ?? this.nextTocUrl,
    );
  }
  
  @override
  String toString() {
    return 'TocRule(chapterList: $chapterList, chapterName: $chapterName)';
  }
}
