/// 规则补全工具 - 对应原 Android 项目的 help/RuleComplete.kt
///
/// 对简单的 JSOUP/XPath/CSS 规则进行自动补全，简化书源规则编写
/// 
/// 例如：
/// - 输入: "div.title" -> 输出: "div.title@text"
/// - 输入: "a.link" -> 输出: "a.link@href"
/// - 输入: "img.cover" -> 输出: "img.cover@src"
library;

import '../utils/string_extensions.dart';

/// 规则补全器
class RuleComplete {
  // 需要补全的规则模式
  static final _needComplete = RegExp(
    r'(?<!(@|/|^|[|%&]{2})(attr|text|ownText|textNodes|href|content|html|alt|all|value|src)(\(\))?)(?<seq>\&{2}|%%|\|{2}|$)',
  );

  // 不能补全的规则（存在 js/json/{{xx}} 等复杂情况）
  static final _notComplete = RegExp(r'^:|^##|\{\{|@js:|<js>|@Json:\|\$\.');

  // 修正从图片获取信息
  static final _fixImgInfo = RegExp(
    r'(?<=(^|tag\.|[\+/@>~| &]))img(?<at>(\[@?.+\]|\.[-\w]+)?)[@/]+text(\(\))?(?<seq>\&{2}|%%|\|{2}|$)',
  );

  // 是否是 XPath 规则
  static final _isXpath = RegExp(r'^//|^@Xpath:');

  /// 对简单规则进行自动补全
  /// 
  /// [rules] 需要补全的规则
  /// [preRule] 预处理规则或列表规则
  /// [type] 补全结果的类型：1-文字(默认), 2-链接, 3-图片
  /// 
  /// 返回：补全后的规则或原规则
  static String? autoComplete(String? rules, {String? preRule, int type = 1}) {
    // 使用 safeTrim() 处理空值
    final trimmedRules = rules.safeTrim();
    if (trimmedRules == null || trimmedRules.isEmpty) {
      return rules;
    }
    
    // 检查是否包含不能补全的模式
    if (_notComplete.hasMatch(trimmedRules)) {
      return rules;
    }
    
    if (preRule != null && _notComplete.hasMatch(preRule)) {
      return rules;
    }

    // 分离尾部规则（##正则 或 ,{参数）
    final splitMatch = RegExp(r'##|,\{').firstMatch(trimmedRules);
    String cleanedRule;
    String tailStr;
    
    if (splitMatch != null) {
      cleanedRule = trimmedRules.substring(0, splitMatch.start);
      tailStr = trimmedRules.substring(splitMatch.start);
    } else {
      cleanedRule = trimmedRules;
      tailStr = '';
    }

    // 根据规则类型确定补全规则
    final String textRule;
    final String linkRule;
    final String imgRule;
    final String imgText;

    if (_isXpath.hasMatch(cleanedRule)) {
      // XPath 规则
      textRule = '//text()\${seq}';
      linkRule = '//@href\${seq}';
      imgRule = '//@src\${seq}';
      imgText = 'img\${at}/@alt\${seq}';
    } else {
      // JSOUP/CSS 规则
      textRule = '@text\${seq}';
      linkRule = '@href\${seq}';
      imgRule = '@src\${seq}';
      imgText = 'img\${at}@alt\${seq}';
    }

    // 根据类型进行补全
    switch (type) {
      case 1: // 文字
        var result = cleanedRule;
        for (final match in _needComplete.allMatches(cleanedRule)) {
          final seq = match.group(1) ?? ''; // (?<seq>...) 是第1个捕获组
          result = result.replaceRange(
            match.start,
            match.end,
            textRule.replaceFirst('\${seq}', seq),
          );
        }
        result = result.replaceAllMapped(_fixImgInfo, (match) {
          final seq = match.group(3) ?? ''; // 第3个捕获组
          final at = match.group(2) ?? '';  // 第2个捕获组
          return imgText.replaceFirst('\${seq}', seq).replaceFirst('\${at}', at);
        });
        return result + tailStr;
      
      case 2: // 链接
        var result = cleanedRule;
        for (final match in _needComplete.allMatches(cleanedRule)) {
          final seq = match.group(1) ?? '';
          result = result.replaceRange(
            match.start,
            match.end,
            linkRule.replaceFirst('\${seq}', seq),
          );
        }
        return result + tailStr;
      
      case 3: // 图片
        var result = cleanedRule;
        for (final match in _needComplete.allMatches(cleanedRule)) {
          final seq = match.group(1) ?? '';
          result = result.replaceRange(
            match.start,
            match.end,
            imgRule.replaceFirst('\${seq}', seq),
          );
        }
        return result + tailStr;
      
      default:
        return rules;
    }
  }
}
