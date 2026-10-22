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
  String? content;

  /// 副文规则（拼接在正文后面，或音频歌词、视频弹幕）
  String? subContent;

  /// 标题规则（有些网站只能在正文中获取标题）
  String? title;
  
  /// 下一内容页URL规则
  @JsonKey(name: 'nextContentUrl')
  String? nextContentUrl;
  
  /// Web JS规则
  @JsonKey(name: 'webJs')
  String? webJs;
  
  /// 来源正则规则
  @JsonKey(name: 'sourceRegex')
  String? sourceRegex;
  
  /// 替换规则
  @JsonKey(name: 'replaceRegex')
  String? replaceRegex;
  
  /// 图片样式（默认大小居中，FULL最大宽度）
  @JsonKey(name: 'imageStyle')
  String? imageStyle;
  
  /// 图片解码JS（图片bytes二次解密js，返回解密后的bytes）
  @JsonKey(name: 'imageDecode')
  String? imageDecode;
  
  /// 购买操作（js或者包含{{js}}的url）
  @JsonKey(name: 'payAction')
  String? payAction;

  /// 监听到事件后执行的回调 JS
  String? callBackJs;

  /// 批量正文规则（支持 JS，对应上游 contentBatch）
  String? contentBatch;

  /// 批量正文每批章节数（对应上游 2026 maxBatchSize，0 表示不启用批量）
  @JsonKey(name: 'maxBatchSize', defaultValue: 0)
  int maxBatchSize;

  ContentRule({
    this.content,
    this.subContent,
    this.title,
    this.nextContentUrl,
    this.webJs,
    this.sourceRegex,
    this.replaceRegex,
    this.imageStyle,
    this.imageDecode,
    this.payAction,
    this.callBackJs,
    this.contentBatch,
    this.maxBatchSize = 0,
  });
  
  factory ContentRule.fromJson(Map<String, dynamic> json) =>
      _$ContentRuleFromJson(json);
  
  Map<String, dynamic> toJson() => _$ContentRuleToJson(this);
  
  ContentRule copyWith({
    String? content,
    String? subContent,
    String? title,
    String? nextContentUrl,
    String? webJs,
    String? sourceRegex,
    String? replaceRegex,
    String? imageStyle,
    String? imageDecode,
    String? payAction,
    String? callBackJs,
    String? contentBatch,
    int? maxBatchSize,
  }) {
    return ContentRule(
      content: content ?? this.content,
      subContent: subContent ?? this.subContent,
      title: title ?? this.title,
      nextContentUrl: nextContentUrl ?? this.nextContentUrl,
      webJs: webJs ?? this.webJs,
      sourceRegex: sourceRegex ?? this.sourceRegex,
      replaceRegex: replaceRegex ?? this.replaceRegex,
      imageStyle: imageStyle ?? this.imageStyle,
      imageDecode: imageDecode ?? this.imageDecode,
      payAction: payAction ?? this.payAction,
      callBackJs: callBackJs ?? this.callBackJs,
      contentBatch: contentBatch ?? this.contentBatch,
      maxBatchSize: maxBatchSize ?? this.maxBatchSize,
    );
  }
  
  @override
  String toString() {
    return 'ContentRule(content: $content, title: $title)';
  }

  /// 结构相等性比较（对应原项目 Kotlin data class 自动生成的 equals）
  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ContentRule &&
        other.content == content &&
        other.title == title &&
        other.nextContentUrl == nextContentUrl &&
        other.webJs == webJs &&
        other.sourceRegex == sourceRegex &&
        other.replaceRegex == replaceRegex &&
        other.imageStyle == imageStyle &&
        other.imageDecode == imageDecode &&
        other.payAction == payAction &&
        other.maxBatchSize == maxBatchSize;
  }

  @override
  int get hashCode => Object.hash(
        content,
        title,
        nextContentUrl,
        webJs,
        sourceRegex,
        replaceRegex,
        imageStyle,
        imageDecode,
        payAction,
        maxBatchSize,
      );
}
