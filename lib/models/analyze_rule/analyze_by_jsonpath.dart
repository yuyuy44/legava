/// JSONPath解析器
/// 
/// 使用json_path包来解析JSON数据
library;

import '../../utils/json_extensions.dart';
import 'package:json_path/json_path.dart';
import './rule_analyzer.dart';

/// JSONPath解析结果
class JsonPathResult {
  final List<dynamic> values;
  
  JsonPathResult(this.values);
  
  /// 获取字符串列表
  List<String> getStringList() {
    return values.map((v) => v.toString().trim()).where((s) => s.isNotEmpty).toList();
  }
  
  /// 获取单个字符串
  String? getString() {
    final texts = getStringList();
    if (texts.isEmpty) return null;
    return texts.join('\n');
  }
  
  /// 获取原始值列表
  List<dynamic> getValues() {
    return values;
  }
}

/// JSONPath解析器
class AnalyzeByJSonPath {
  dynamic _jsonObject;
  
  /// 构造函数
  /// 
  /// [json] 可以是String、Map或List
  AnalyzeByJSonPath(dynamic json) {
    _parse(json);
  }
  
  /// 解析JSON
  void _parse(dynamic json) {
    if (json is String) {
      // 使用 JsonExtensions.decode()
      _jsonObject = JsonExtensions.decode(json);
      if (_jsonObject == null) {
        print('[JSONPath] Failed to parse JSON');
      }
    } else {
      _jsonObject = json;
    }
  }
  
  /// 执行JSONPath查询
  List<dynamic>? _getResult(String jsonPath) {
    if (_jsonObject == null) return null;
    
    try {
      final path = JsonPath(jsonPath);
      final result = path.read(_jsonObject);
      return result.map((match) => match.value).toList();
    } catch (e) {
      print('[JSONPath] Error executing query "$jsonPath": $e');
      return null;
    }
  }
  
  /// 获取元素列表
  List<dynamic>? getElements(String jsonPath) {
    if (jsonPath.isEmpty) return null;
    
    final ruleAnalyzer = RuleAnalyzer(jsonPath);
    final rules = ruleAnalyzer.splitRule(['&&', '||', '%%']);
    
    if (rules.length == 1) {
      return _getResult(rules[0]);
    } else {
      final results = <List<dynamic>>[];
      for (final rl in rules) {
        final temp = getElements(rl);
        if (temp != null && temp.isNotEmpty) {
          results.add(temp);
          if (ruleAnalyzer.elementsType == '||') {
            break;
          }
        }
      }
      
      if (results.isEmpty) return [];
      
      final jxNodes = <dynamic>[];
      if (ruleAnalyzer.elementsType == '%%') {
        // 交错合并
        for (var i = 0; i < results[0].length; i++) {
          for (final temp in results) {
            if (i < temp.length) {
              jxNodes.add(temp[i]);
            }
          }
        }
      } else {
        // 顺序合并
        for (final temp in results) {
          jxNodes.addAll(temp);
        }
      }
      
      return jxNodes;
    }
  }
  
  /// 获取字符串列表
  List<String> getStringList(String jsonPath) {
    final result = <String>[];
    final ruleAnalyzer = RuleAnalyzer(jsonPath);
    final rules = ruleAnalyzer.splitRule(['&&', '||', '%%']);
    
    if (rules.length == 1) {
      final values = _getResult(jsonPath);
      if (values != null) {
        for (final value in values) {
          final text = value.toString().trim();
          if (text.isNotEmpty) {
            result.add(text);
          }
        }
      }
      return result;
    } else {
      final results = <List<String>>[];
      for (final rl in rules) {
        final temp = getStringList(rl);
        if (temp.isNotEmpty) {
          results.add(temp);
          if (ruleAnalyzer.elementsType == '||') {
            break;
          }
        }
      }
      
      if (results.isEmpty) return [];
      
      if (ruleAnalyzer.elementsType == '%%') {
        // 交错合并
        for (var i = 0; i < results[0].length; i++) {
          for (final temp in results) {
            if (i < temp.length) {
              result.add(temp[i]);
            }
          }
        }
      } else {
        // 顺序合并
        for (final temp in results) {
          result.addAll(temp);
        }
      }
    }
    
    return result;
  }
  
  /// 获取单个字符串
  String? getString(String rule) {
    if (rule.isEmpty) return null;
    
    final ruleAnalyzer = RuleAnalyzer(rule, code: true); // 代码模式
    final rules = ruleAnalyzer.splitRule(['&&', '||']);
    
    if (rules.length == 1) {
      ruleAnalyzer.reSetPos(); // 将pos重置为0，复用解析器
      
      // 替换内嵌规则
      final result = ruleAnalyzer.innerRule(
        '{\$.',
        startStep: 2,
        endStep: 1,
        fr: (innerRule) => getString(innerRule),
      );
      
      if (result.isNotEmpty) {
        // 有内嵌规则替换结果
        return result;
      } else {
        // 无内嵌规则，执行普通JSONPath查询
        final values = _getResult(rule);
        if (values != null && values.isNotEmpty) {
          final texts = values
              .map((v) => v.toString().trim())
              .where((t) => t.isNotEmpty)
              .toList();
          
          if (texts.isNotEmpty) {
            return texts.join('\n');
          }
        }
        return null;
      }
    } else {
      final textList = <String>[];
      for (final rl in rules) {
        final temp = getString(rl.trim());
        if (temp != null && temp.isNotEmpty) {
          textList.add(temp);
          if (ruleAnalyzer.elementsType == '||') {
            break;
          }
        }
      }
      return textList.isEmpty ? null : textList.join('\n');
    }
  }
  
  /// 获取原始对象
  dynamic getObject(String jsonPath) {
    final values = _getResult(jsonPath);
    if (values == null || values.isEmpty) return null;
    return values.first;
  }
  
  /// 获取对象列表
  List<dynamic>? getObjectList(String jsonPath) {
    return getElements(jsonPath);
  }
}
