/// 书籍内容数据类
///
/// 对应原项目: io.legado.app.help.book.BookContent
library;

import '../../data/entities/replace_rule.dart';

/// 处理后的书籍内容（对应原项目 data class BookContent）
class BookContent {
  /// 是否已去除重复标题
  final bool sameTitleRemoved;

  /// 内容段落列表（对应原项目 textList）
  final List<String> textList;

  /// 生效的替换规则列表
  final List<ReplaceRule>? effectiveReplaceRules;

  BookContent({
    required this.sameTitleRemoved,
    required this.textList,
    required this.effectiveReplaceRules,
  });

  /// 对应原项目 override fun toString(): String { return textList.joinToString("\n") }
  @override
  String toString() {
    return textList.join('\n');
  }
}
