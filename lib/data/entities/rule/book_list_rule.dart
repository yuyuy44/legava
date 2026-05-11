/// 书籍列表规则接口
/// 
/// 对应原项目: data/entities/rule/BookListRule.kt
library;

/// 书籍列表规则
abstract class BookListRule {
  /// 书籍列表规则
  String? bookList;
  
  /// 书名规则
  String? name;
  
  /// 作者规则
  String? author;
  
  /// 简介规则
  String? intro;
  
  /// 分类规则
  String? kind;
  
  /// 最新章节规则
  String? lastChapter;
  
  /// 更新时间规则
  String? updateTime;
  
  /// 书籍URL规则
  String? bookUrl;
  
  /// 封面URL规则
  String? coverUrl;
  
  /// 字数规则
  String? wordCount;
}
