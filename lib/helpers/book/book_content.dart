/// 书籍内容数据类
/// 
/// 对应原项目: io.legado.app.help.book.BookContent
library;

import '../../data/entities/replace_rule.dart';

/// 处理后的书籍内容
class BookContent {
  /// 是否已去除重复标题
  final bool sameTitleRemoved;
  
  /// 内容段落列表
  final List<String> contents;
  
  /// 生效的替换规则列表
  final List<ReplaceRule>? effectiveReplaceRules;

  BookContent({
    required this.sameTitleRemoved,
    required this.contents,
    this.effectiveReplaceRules,
  });
}
