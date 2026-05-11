/// 书籍信息解析规则
/// 
/// 对应原项目: data/entities/rule/BookInfoRule.kt
library;

import 'package:json_annotation/json_annotation.dart';

part 'book_info_rule.g.dart';

/// 书籍详情页规则
@JsonSerializable()
class BookInfoRule {
  /// 初始化规则
  final String? init;
  
  /// 书名规则
  final String? name;
  
  /// 作者规则
  final String? author;
  
  /// 简介规则
  final String? intro;
  
  /// 分类规则
  final String? kind;
  
  /// 最新章节规则
  @JsonKey(name: 'lastChapter')
  final String? lastChapter;
  
  /// 更新时间规则
  @JsonKey(name: 'updateTime')
  final String? updateTime;
  
  /// 封面URL规则
  @JsonKey(name: 'coverUrl')
  final String? coverUrl;
  
  /// 目录URL规则
  @JsonKey(name: 'tocUrl')
  final String? tocUrl;
  
  /// 字数规则
  @JsonKey(name: 'wordCount')
  final String? wordCount;
  
  /// 是否可重命名
  @JsonKey(name: 'canReName')
  final String? canReName;
  
  /// 下载URL规则
  @JsonKey(name: 'downloadUrls')
  final String? downloadUrls;
  
  const BookInfoRule({
    this.init,
    this.name,
    this.author,
    this.intro,
    this.kind,
    this.lastChapter,
    this.updateTime,
    this.coverUrl,
    this.tocUrl,
    this.wordCount,
    this.canReName,
    this.downloadUrls,
  });
  
  factory BookInfoRule.fromJson(Map<String, dynamic> json) =>
      _$BookInfoRuleFromJson(json);
  
  Map<String, dynamic> toJson() => _$BookInfoRuleToJson(this);
  
  BookInfoRule copyWith({
    String? init,
    String? name,
    String? author,
    String? intro,
    String? kind,
    String? lastChapter,
    String? updateTime,
    String? coverUrl,
    String? tocUrl,
    String? wordCount,
    String? canReName,
    String? downloadUrls,
  }) {
    return BookInfoRule(
      init: init ?? this.init,
      name: name ?? this.name,
      author: author ?? this.author,
      intro: intro ?? this.intro,
      kind: kind ?? this.kind,
      lastChapter: lastChapter ?? this.lastChapter,
      updateTime: updateTime ?? this.updateTime,
      coverUrl: coverUrl ?? this.coverUrl,
      tocUrl: tocUrl ?? this.tocUrl,
      wordCount: wordCount ?? this.wordCount,
      canReName: canReName ?? this.canReName,
      downloadUrls: downloadUrls ?? this.downloadUrls,
    );
  }
  
  @override
  String toString() {
    return 'BookInfoRule(name: $name, author: $author, intro: $intro)';
  }
}
