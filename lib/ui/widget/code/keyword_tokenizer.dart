/// 关键词分词器 - 对应原项目的 KeywordTokenizer.kt
///
/// 功能：为代码编辑器提供自动完成分词逻辑
library;

/// 关键词分词器
class KeywordTokenizer {
  /// 查找 token 起始位置
  ///
  /// 从光标位置向前查找，找到空格、换行或左括号的位置
  int findTokenStart(String text, int cursor) {
    final sequenceStr = text.substring(0, cursor);
    final spaceIndex = sequenceStr.lastIndexOf(' ');
    final lineIndex = sequenceStr.lastIndexOf('\n');
    final bracketIndex = sequenceStr.lastIndexOf('(');

    final index = [
      spaceIndex,
      lineIndex,
      bracketIndex,
    ].reduce((a, b) => a > b ? a : b);

    if (index == -1) return 0;
    return (index + 1 < text.length) ? index + 1 : index;
  }

  /// 查找 token 结束位置
  int findTokenEnd(String text, int cursor) {
    return text.length;
  }

  /// 终止 token（添加后缀）
  String terminateToken(String text) {
    return text;
  }
}
