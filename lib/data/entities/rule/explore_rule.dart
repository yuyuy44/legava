/// 发现页解析规则
/// 
/// 对应原项目: data/entities/rule/ExploreRule.kt
library;

import 'package:json_annotation/json_annotation.dart';
import 'book_list_rule.dart';

part 'explore_rule.g.dart';

/// 发现结果规则
@JsonSerializable()
class ExploreRule implements BookListRule {
  @override
  String? bookList;
  
  @override
  String? name;
  
  @override
  String? author;
  
  @override
  String? intro;
  
  @override
  String? kind;
  
  @override
  @JsonKey(name: 'lastChapter')
  String? lastChapter;
  
  @override
  @JsonKey(name: 'updateTime')
  String? updateTime;
  
  @override
  @JsonKey(name: 'bookUrl')
  String? bookUrl;
  
  @override
  @JsonKey(name: 'coverUrl')
  String? coverUrl;
  
  @override
  @JsonKey(name: 'wordCount')
  String? wordCount;
  
  ExploreRule({
    this.bookList,
    this.name,
    this.author,
    this.intro,
    this.kind,
    this.lastChapter,
    this.updateTime,
    this.bookUrl,
    this.coverUrl,
    this.wordCount,
  });
  
  factory ExploreRule.fromJson(Map<String, dynamic> json) =>
      _$ExploreRuleFromJson(json);
  
  Map<String, dynamic> toJson() => _$ExploreRuleToJson(this);
  
  ExploreRule copyWith({
    String? bookList,
    String? name,
    String? author,
    String? intro,
    String? kind,
    String? lastChapter,
    String? updateTime,
    String? bookUrl,
    String? coverUrl,
    String? wordCount,
  }) {
    return ExploreRule(
      bookList: bookList ?? this.bookList,
      name: name ?? this.name,
      author: author ?? this.author,
      intro: intro ?? this.intro,
      kind: kind ?? this.kind,
      lastChapter: lastChapter ?? this.lastChapter,
      updateTime: updateTime ?? this.updateTime,
      bookUrl: bookUrl ?? this.bookUrl,
      coverUrl: coverUrl ?? this.coverUrl,
      wordCount: wordCount ?? this.wordCount,
    );
  }
  
  @override
  String toString() {
    return 'ExploreRule(bookList: $bookList, name: $name, author: $author)';
  }
}
