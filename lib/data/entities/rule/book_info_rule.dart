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
  String? init;
  
  /// 书名规则
  String? name;
  
  /// 作者规则
  String? author;
  
  /// 简介规则
  String? intro;
  
  /// 分类规则
  String? kind;
  
  /// 最新章节规则
  @JsonKey(name: 'lastChapter')
  String? lastChapter;
  
  /// 更新时间规则
  @JsonKey(name: 'updateTime')
  String? updateTime;
  
  /// 封面URL规则
  @JsonKey(name: 'coverUrl')
  String? coverUrl;
  
  /// 目录URL规则
  @JsonKey(name: 'tocUrl')
  String? tocUrl;
  
  /// 字数规则
  @JsonKey(name: 'wordCount')
  String? wordCount;
  
  /// 是否可重命名
  @JsonKey(name: 'canReName')
  String? canReName;
  
  /// 下载URL规则
  @JsonKey(name: 'downloadUrls')
  String? downloadUrls;
  
  BookInfoRule({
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

  /// 结构相等性比较（对应原项目 Kotlin data class 自动生成的 equals）
  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is BookInfoRule &&
        other.init == init &&
        other.name == name &&
        other.author == author &&
        other.intro == intro &&
        other.kind == kind &&
        other.lastChapter == lastChapter &&
        other.updateTime == updateTime &&
        other.coverUrl == coverUrl &&
        other.tocUrl == tocUrl &&
        other.wordCount == wordCount &&
        other.canReName == canReName &&
        other.downloadUrls == downloadUrls;
  }

  @override
  int get hashCode => Object.hash(
        init,
        name,
        author,
        intro,
        kind,
        lastChapter,
        updateTime,
        coverUrl,
        tocUrl,
        wordCount,
        canReName,
        downloadUrls,
      );
}
