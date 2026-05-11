/// 源规则 - 对应原 Android 项目的 model/analyzeRule/AnalyzeRule.kt 中的 SourceRule 内部类
///
/// 用于表示解析规则的各个组成部分
library;

/// 解析模式
enum AnalyzeMode {
  Default,  // 默认（CSS选择器）
  Js,       // JavaScript
  Json,     // JSONPath
  XPath,    // XPath
  Regex,    // 正则表达式
}

/// 源规则类
class SourceRule {
  /// AnalyzeRule 引用（用于调用外部方法）
  final dynamic _analyzer;
  
  /// 规则字符串
  String rule;
  
  /// 解析模式
  AnalyzeMode mode;
  
  /// 替换正则表达式
  String replaceRegex;
  
  /// 替换内容
  String replacement;
  
  /// 是否只替换第一个匹配
  bool replaceFirst;
  
  /// 变量映射表（put操作）
  final Map<String, String> putMap;
  
  /// 规则参数列表
  final List<String> _ruleParam;
  
  /// 规则类型列表
  final List<int> _ruleType;
  
  /// 常量定义
  static const int _getRuleType = -2;
  static const int _jsRuleType = -1;
  static const int _defaultRuleType = 0;
  
  /// 构造函数
  SourceRule(this._analyzer, String ruleStr, {this.mode = AnalyzeMode.Default})
      : rule = ruleStr,
        replaceRegex = '',
        replacement = '',
        replaceFirst = false,
        putMap = {},
        _ruleParam = [],
        _ruleType = [] {
    _parseRule(ruleStr);
  }
  
  /// 解析规则字符串
  void _parseRule(String ruleStr) {
    var processedRule = ruleStr;
    
    // 处理 put 操作: @put:key=value
    final putPattern = RegExp(r'@put:(\w+)=([^&|]+)');
    final putMatches = putPattern.allMatches(processedRule);
    for (final match in putMatches) {
      if (match.groupCount >= 2) {
        final key = match.group(1)!;
        final value = match.group(2)!;
        putMap[key] = value;
      }
    }
    processedRule = processedRule.replaceAll(putPattern, '');
    
    // 处理替换操作: ##regex##replacement 或 ##regex##replacement#first
    final replacePattern = RegExp(r'##([^#]*)##([^#]*)(?:#(first))?');
    final replaceMatch = replacePattern.firstMatch(processedRule);
    if (replaceMatch != null && replaceMatch.groupCount >= 2) {
      replaceRegex = replaceMatch.group(1) ?? '';
      replacement = replaceMatch.group(2) ?? '';
      replaceFirst = replaceMatch.group(3) == 'first';
      processedRule = processedRule.replaceAll(replacePattern, '');
    }
    
    // 识别规则模式前缀
    if (mode == AnalyzeMode.Default) {
      final lowerRule = processedRule.toLowerCase();
      if (lowerRule.startsWith('@js:')) {
        mode = AnalyzeMode.Js;
        processedRule = processedRule.substring(4);
      } else if (lowerRule.startsWith('@json:')) {
        mode = AnalyzeMode.Json;
        processedRule = processedRule.substring(6);
      } else if (lowerRule.startsWith('@xpath:')) {
        mode = AnalyzeMode.XPath;
        processedRule = processedRule.substring(7);
      } else if (lowerRule.startsWith('@css:')) {
        mode = AnalyzeMode.Default;
        processedRule = processedRule.substring(5);
      } else if (lowerRule.startsWith('@regex:')) {
        mode = AnalyzeMode.Regex;
        processedRule = processedRule.substring(7);
      }
    }
    
    // 预解析 @get:{} 和 {{}} 表达式
    _parseEvalExpressions(processedRule);
    
    rule = processedRule.trim();
  }
  
  /// 补充规则（处理@get:{}和{{}}变量替换）
  Future<void> makeUpRule(dynamic result) async {
    if (_ruleParam.isEmpty) {
      // 没有需要替换的表达式，直接处理正则
      _processReplaceRegex();
      return;
    }
    
    final infoVal = StringBuffer();
    
    // 倒序遍历 ruleParam
    for (int i = _ruleParam.length - 1; i >= 0; i--) {
      final regType = _ruleType[i];
      
      if (regType > _defaultRuleType) {
        // 正则分组引用 $1, $2...
        if (result is List) {
          if (result.length > regType && result[regType] != null) {
            infoVal.write(result[regType]);
          }
        } else if (result is String) {
          // 如果是字符串，尝试按 ## 分割
          final parts = result.split('##');
          if (parts.length > regType) {
            infoVal.write(parts[regType].trim());
          }
        } else {
          infoVal.write(_ruleParam[i]);
        }
      } else if (regType == _jsRuleType) {
        // JS 表达式 {{...}}
        if (_isRule(_ruleParam[i])) {
          // 如果是规则，递归解析
          final ruleList = _analyzer.getOrCreateSingleSourceRule(_ruleParam[i]);
          if (ruleList.isNotEmpty) {
            final value = await _analyzer.getStringFromRules(ruleList);
            infoVal.write(value);
          }
        } else {
          // 执行 JS 代码
          try {
            final jsResult = _analyzer.evalJS(_ruleParam[i], result);
            if (jsResult != null) {
              if (jsResult is num && jsResult % 1.0 == 0) {
                infoVal.write(jsResult.toInt());
              } else {
                infoVal.write(jsResult.toString());
              }
            }
          } catch (e) {
            print('JS执行错误: $e');
          }
        }
      } else if (regType == _getRuleType) {
        // @get:{key} 变量
        final value = await _analyzer.get(_ruleParam[i]);
        infoVal.write(value);
      } else {
        // 默认：直接插入文本
        infoVal.write(_ruleParam[i]);
      }
    }
    
    // 用替换后的值重建 rule
    rule = infoVal.toString();
    
    // 处理 ##regex##replacement
    _processReplaceRegex();
  }
  
  /// 处理正则替换
  void _processReplaceRegex() {
    final ruleStrS = rule.split('##');
    rule = ruleStrS[0].trim();
    if (ruleStrS.length > 1) {
      replaceRegex = ruleStrS[1];
    }
    if (ruleStrS.length > 2) {
      replacement = ruleStrS[2];
    }
    if (ruleStrS.length > 3) {
      replaceFirst = true;
    }
  }
  
  /// 判断是否是规则
  bool _isRule(String ruleStr) {
    return ruleStr.startsWith('@') ||
           ruleStr.startsWith(r'$.') ||
           ruleStr.startsWith(r'$[') ||
           ruleStr.startsWith('//');
  }
  
  /// 预解析 @get:{} 和 {{}} 表达式
  void _parseEvalExpressions(String ruleStr) {
    // 正则表达式：匹配 @get:{...} 或 {{...}}
    final evalPattern = RegExp(r'@get:\{[^}]+\}|\{\{[\w\W]*?\}\}', caseSensitive: false);
    final matches = evalPattern.allMatches(ruleStr);
    
    for (final match in matches) {
      final tmp = match.group(0)!;
      
      if (tmp.toLowerCase().startsWith('@get:')) {
        // @get:{key}
        _ruleType.add(_getRuleType);
        _ruleParam.add(tmp.substring(6, tmp.length - 1));
      } else if (tmp.startsWith('{{')) {
        // {{expression}}
        _ruleType.add(_jsRuleType);
        _ruleParam.add(tmp.substring(2, tmp.length - 2));
      }
    }
  }
  
  /// 获取参数数量
  int getParamSize() {
    return _ruleParam.length;
  }
  
  /// 添加规则参数
  void addRuleParam(String param, int type) {
    _ruleParam.add(param);
    _ruleType.add(type);
  }
  
  @override
  String toString() {
    return 'SourceRule{rule: $rule, mode: $mode, replaceRegex: $replaceRegex}';
  }
}
