/// 搜索关键词合法性校验。
///
/// JS 桥接里同步方法拿到异步返回值时，`Future<dynamic>.toString()` 会变成
/// `Instance of 'Future<dynamic>'`。这类值不是关键词，写入历史后会让后续搜索
/// 拼出 `.../Instance of 'Future<dynamic>'/search` 这样的非法 URL。
library;

class SearchKeywordInput {
  const SearchKeywordInput._();

  /// 返回合法关键词；非法输入统一返回 null。
  static String? clean(Object? value) {
    if (value == null || value is Future) return null;
    final text = value.toString().trim();
    if (text.isEmpty) return null;
    final lower = text.toLowerCase();
    if (lower.contains("instance of 'future") ||
        lower.contains('future<') ||
        lower.contains('[object promise]') ||
        lower.startsWith('promise {')) {
      return null;
    }
    return text;
  }

  static bool isValid(Object? value) => clean(value) != null;
}
