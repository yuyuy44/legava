/// 源规则 - 对应原 Android 项目的 model/analyzeRule/AnalyzeRule.kt 中的 SourceRule 内部类
///
/// 用于表示解析规则的各个组成部分
library;

import 'dart:convert';

/// 标记是否已记录过非标准JSON警告
bool _loggedNonStandardJSON = false;

/// 解析模式
enum AnalyzeMode {
  Default, // 默认（CSS选择器）
  Js, // JavaScript
  Json, // JSONPath
  XPath, // XPath
  Regex, // 正则表达式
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

    // 处理 put 操作: @put:{"key":"value"} (JSON格式) 或 @put:key=value (简单格式)
    // 优先匹配JSON格式
    final putJsonPattern = RegExp(r'@put:\{[^}]+\}', caseSensitive: false);
    final putSimplePattern = RegExp(
      r'@put:(\w+)=([^&|]+)',
      caseSensitive: false,
    );

    // 先处理JSON格式
    final jsonMatches = putJsonPattern.allMatches(processedRule);
    for (final match in jsonMatches) {
      final putJsonStr = match.group(0)?.substring(5); // 去掉 "@put:"
      if (putJsonStr != null && putJsonStr.isNotEmpty) {
        try {
          // 尝试使用严格模式解析JSON
          final putJson = _parseJson(putJsonStr);
          if (putJson != null) {
            putMap.addAll(putJson);
          }
        } catch (e) {
          // JSON格式不规范时输出警告（仅警告一次）
          if (!_loggedNonStandardJSON) {
            print('≡@put 规则 JSON 格式不规范，请改为规范格式');
            _loggedNonStandardJSON = true;
          }
          // 尝试宽松模式解析
          try {
            final putJson = _parseJsonLenient(putJsonStr);
            if (putJson != null) {
              putMap.addAll(putJson);
            }
          } catch (_) {
            // 解析失败，跳过
          }
        }
      }
    }
    processedRule = processedRule.replaceAll(putJsonPattern, '');

    // 再处理简单格式 @put:key=value
    final simpleMatches = putSimplePattern.allMatches(processedRule);
    for (final match in simpleMatches) {
      if (match.groupCount >= 2) {
        final key = match.group(1)!;
        final value = match.group(2)!;
        putMap[key] = value;
      }
    }
    processedRule = processedRule.replaceAll(putSimplePattern, '');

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
  /// 同步方法 - 对齐原项目 fun makeUpRule(result: Any?)
  void makeUpRule(dynamic result) {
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
            final value = _analyzer.getStringFromRules(ruleList);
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
        final value = _analyzer.get(_ruleParam[i]);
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

  /// 补充规则（异步版本 - 支持ajax/webView等异步操作）
  ///
  /// 对应同步方法 makeUpRule，当规则中包含 {{js}} 表达式且
  /// JS 代码可能包含 ajax/webView 等异步调用时，必须使用此异步版本
  Future<void> makeUpRuleAsync(dynamic result) async {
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
          // 如果是规则，递归解析（异步）
          final ruleList = _analyzer.getOrCreateSingleSourceRule(_ruleParam[i]);
          if (ruleList.isNotEmpty) {
            final value = await _analyzer.getStringFromRulesAsync(ruleList);
            infoVal.write(value);
          }
        } else {
          // 执行 JS 代码（异步）
          try {
            final jsResult = await _analyzer.evalJSAsync(_ruleParam[i], result: result);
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
        final value = _analyzer.get(_ruleParam[i]);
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
    final evalPattern = RegExp(
      r'@get:\{[^}]+\}|\{\{[\w\W]*?\}\}',
      caseSensitive: false,
    );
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

  /// 解析JSON字符串（严格模式）
  Map<String, String>? _parseJson(String jsonStr) {
    final dynamic result = JsonDecoder().convert(jsonStr);
    if (result is Map) {
      return result.map(
        (key, value) => MapEntry(key.toString(), value.toString()),
      );
    }
    return null;
  }

  /// 解析JSON字符串（宽松模式）
  Map<String, String>? _parseJsonLenient(String jsonStr) {
    // 尝试处理不规范的JSON（如单引号、没有引号的键）
    String processed = jsonStr;

    // 将单引号替换为双引号（简单处理）
    processed = processed.replaceAll("'", '"');

    // 尝试解析
    return _parseJson(processed);
  }
}
