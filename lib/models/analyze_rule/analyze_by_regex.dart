/// 正则表达式解析器
/// 
/// 对应原项目: model/analyzeRule/AnalyzeByRegex.kt
library;

/// 正则表达式解析器
/// 
/// 支持多级正则匹配和分组提取
class AnalyzeByRegex {
  /// 获取单个元素
  /// 
  /// [content] 待解析的内容
  /// [patterns] 正则表达式数组（支持多级匹配）
  /// [index] 当前处理的规则索引
  /// 
  /// 返回: 匹配结果列表（包含完整匹配和所有分组），未匹配返回null
  static List<String>? getElement(
    String content,
    List<String> patterns, [
    int index = 0,
  ]) {
    var vIndex = index;
    
    // 编译当前规则的正则表达式
    final regex = RegExp(patterns[vIndex]);
    final match = regex.firstMatch(content);
    
    if (match == null) {
      return null;
    }
    
    // 判断是否是最后一个规则
    if (vIndex + 1 == patterns.length) {
      // 是最后一个规则，提取所有分组
      final info = <String>[];
      
      // group(0)是完整匹配，group(1..n)是捕获组
      for (var groupIndex = 0; groupIndex <= match.groupCount; groupIndex++) {
        info.add(match.group(groupIndex) ?? '');
      }
      
      return info;
    } else {
      // 不是最后一个规则，将所有匹配结果拼接后递归处理
      final allMatches = regex.allMatches(content);
      final result = allMatches.map((m) => m.group(0) ?? '').join();
      
      return getElement(result, patterns, ++vIndex);
    }
  }
  
  /// 获取多个元素
  /// 
  /// [content] 待解析的内容
  /// [patterns] 正则表达式数组（支持多级匹配）
  /// [index] 当前处理的规则索引
  /// 
  /// 返回: 匹配结果列表的列表，每个子列表包含一个匹配的完整信息和分组
  static List<List<String>> getElements(
    String content,
    List<String> patterns, [
    int index = 0,
  ]) {
    var vIndex = index;
    
    // 编译当前规则的正则表达式
    final regex = RegExp(patterns[vIndex]);
    final matches = regex.allMatches(content).toList();
    
    if (matches.isEmpty) {
      return [];
    }
    
    // 判断是否是最后一个规则
    if (vIndex + 1 == patterns.length) {
      // 是最后一个规则，提取所有匹配
      final books = <List<String>>[];
      
      for (final match in matches) {
        final info = <String>[];
        
        // 提取所有分组
        for (var groupIndex = 0; groupIndex <= match.groupCount; groupIndex++) {
          info.add(match.group(groupIndex) ?? '');
        }
        
        books.add(info);
      }
      
      return books;
    } else {
      // 不是最后一个规则，将所有匹配结果拼接后递归处理
      final result = matches.map((m) => m.group(0) ?? '').join();
      
      return getElements(result, patterns, ++vIndex);
    }
  }
  
  /// 简化的单次正则匹配
  /// 
  /// [content] 待解析的内容
  /// [pattern] 正则表达式
  /// 
  /// 返回: 所有匹配结果的列表
  static List<String> matchSimple(String content, String pattern) {
    final regex = RegExp(pattern);
    final matches = regex.allMatches(content);
    
    return matches.map((m) => m.group(0) ?? '').toList();
  }
  
  /// 简化的单次正则匹配（只取第一个）
  /// 
  /// [content] 待解析的内容
  /// [pattern] 正则表达式
  /// 
  /// 返回: 第一个匹配结果，未匹配返回null
  static String? matchFirst(String content, String pattern) {
    final regex = RegExp(pattern);
    final match = regex.firstMatch(content);
    
    return match?.group(0);
  }
}
