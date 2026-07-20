/// 搜索解析规则
/// 
/// 对应原项目: data/entities/rule/SearchRule.kt
library;

import 'package:json_annotation/json_annotation.dart';
import 'book_list_rule.dart';

part 'search_rule.g.dart';

/// 搜索结果处理规则
@JsonSerializable()
class SearchRule implements BookListRule {
  /// 校验关键字
  @JsonKey(name: 'checkKeyWord')
  String? checkKeyWord;
  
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
  
  SearchRule({
    this.checkKeyWord,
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
  
  factory SearchRule.fromJson(Map<String, dynamic> json) =>
      _$SearchRuleFromJson(json);
  
  Map<String, dynamic> toJson() => _$SearchRuleToJson(this);
  
  SearchRule copyWith({
    String? checkKeyWord,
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
    return SearchRule(
      checkKeyWord: checkKeyWord ?? this.checkKeyWord,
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
    return 'SearchRule(checkKeyWord: $checkKeyWord, bookList: $bookList, name: $name)';
  }

  /// 结构相等性比较（对应原项目 Kotlin data class 自动生成的 equals）
  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SearchRule &&
        other.checkKeyWord == checkKeyWord &&
        other.bookList == bookList &&
        other.name == name &&
        other.author == author &&
        other.intro == intro &&
        other.kind == kind &&
        other.lastChapter == lastChapter &&
        other.updateTime == updateTime &&
        other.bookUrl == bookUrl &&
        other.coverUrl == coverUrl &&
        other.wordCount == wordCount;
  }

  @override
  int get hashCode => Object.hash(
        checkKeyWord,
        bookList,
        name,
        author,
        intro,
        kind,
        lastChapter,
        updateTime,
        bookUrl,
        coverUrl,
        wordCount,
      );
}
