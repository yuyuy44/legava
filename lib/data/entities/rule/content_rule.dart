/// 正文处理规则
/// 
/// 对应原项目: data/entities/rule/ContentRule.kt
library;

import 'package:json_annotation/json_annotation.dart';

part 'content_rule.g.dart';

/// 正文处理规则
@JsonSerializable()
class ContentRule {
  /// 内容规则
  final String? content;
  
  /// 标题规则（有些网站只能在正文中获取标题）
  final String? title;
  
  /// 下一内容页URL规则
  @JsonKey(name: 'nextContentUrl')
  final String? nextContentUrl;
  
  /// Web JS规则
  @JsonKey(name: 'webJs')
  final String? webJs;
  
  /// 来源正则规则
  @JsonKey(name: 'sourceRegex')
  final String? sourceRegex;
  
  /// 替换规则
  @JsonKey(name: 'replaceRegex')
  final String? replaceRegex;
  
  /// 图片样式（默认大小居中，FULL最大宽度）
  @JsonKey(name: 'imageStyle')
  final String? imageStyle;
  
  /// 图片解码JS（图片bytes二次解密js，返回解密后的bytes）
  @JsonKey(name: 'imageDecode')
  final String? imageDecode;
  
  /// 购买操作（js或者包含{{js}}的url）
  @JsonKey(name: 'payAction')
  final String? payAction;
  
  const ContentRule({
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
  
  ContentRule copyWith({
    String? content,
    String? title,
    String? nextContentUrl,
    String? webJs,
    String? sourceRegex,
    String? replaceRegex,
    String? imageStyle,
    String? imageDecode,
    String? payAction,
  }) {
    return ContentRule(
      content: content ?? this.content,
      title: title ?? this.title,
      nextContentUrl: nextContentUrl ?? this.nextContentUrl,
      webJs: webJs ?? this.webJs,
      sourceRegex: sourceRegex ?? this.sourceRegex,
      replaceRegex: replaceRegex ?? this.replaceRegex,
      imageStyle: imageStyle ?? this.imageStyle,
      imageDecode: imageDecode ?? this.imageDecode,
      payAction: payAction ?? this.payAction,
    );
  }
  
  @override
  String toString() {
    return 'ContentRule(content: $content, title: $title)';
  }
}
