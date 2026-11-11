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

  /// 标题在整章文本中的长度（含每行末尾换行）。
  ///
  /// 对应上游 BookContent.titleLength：排版把标题排成行，搜索坐标要能与
  /// 排版坐标比较，就必须知道标题占了多少字符。
  final int titleLength;

  /// 重新加回正文的标题（对应上游 BookContent.displayTitle）
  final String? displayTitle;

  BookContent({
    required this.sameTitleRemoved,
    required this.textList,
    required this.effectiveReplaceRules,
    this.titleLength = 0,
    this.displayTitle,
  });

  /// 对应原项目 override fun toString(): String { return textList.joinToString("\n") }
  @override
  String toString() {
    return textList.join('\n');
  }
}
