/// 源规则 - 对应原 Android 项目的 model/analyzeRule/AnalyzeRule.kt 中的 SourceRule 内部类
///
/// 用于表示解析规则的各个组成部分
library;

import 'dart:convert';

/// 标记是否已记录过非标准JSON警告
bool _loggedNonStandardJSON = false;

/// 解析模式
enum AnalyzeMode {
  defaultMode, // 默认（CSS选择器）
  js, // JavaScript
  webJs, // WebView 内 JavaScript（对应上游 Mode.WebJs，规则前缀 @webjs:）
  json, // JSONPath
  xpath, // XPath
  regex, // 正则表达式
}

/// 源规则类
class SourceRule {
  /// AnalyzeRule 引用（用于调用外部方法）
  final dynamic _analyzer;

  /// 规则字符串
  String rule;

  /// 解析模式
  AnalyzeMode mode;

  /// 是否为JSON内容（对应原项目 isJSON）
  final bool _isJSON;

  /// 替换正则表达式
  String replaceRegex;

  /// 替换内容
  String replacement;

  /// 是否只替换第一个匹配
  bool replaceFirst;

  /// 是否由**显式** `@regex:` 前缀进入正则模式
  ///
  /// 原项目没有 `@regex:` 前缀（两份 legado 源码都搜不到，`jsHelp.md` 也没记载），
  /// 它是 legava 自己的扩展。区别在于：
  /// - 显式 `@regex:...` -> 真的对内容跑正则（本端扩展行为，保留）
  /// - 隐式（规则里出现 `$1` 这类分组引用，`splitRegex` 会把 mode 改成 Regex）
  ///   -> 原项目 `getString` / `getStringList` 的 `when` **没有** `Mode.Regex`
  ///      分支，落到 `else -> rule`，即**返回规则本身**（`$1` 已由
  ///      `makeUpRule` 替换成上一次的分组）。
  ///
  /// 详见 `analyze_rule_tool.dart` 的 `_executeRule`。
  bool isExplicitRegex = false;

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
  SourceRule(
    this._analyzer,
    String ruleStr, {
    this.mode = AnalyzeMode.defaultMode,
    this._isJSON = false,
  }) : rule = ruleStr,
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
    final putJsonPattern = _putJsonPattern;
    final putSimplePattern = _putSimplePattern;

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
          // JSON格式不规范时仅警告一次
          if (!_loggedNonStandardJSON) {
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
    final replacePattern = _replacePattern;
    final replaceMatch = replacePattern.firstMatch(processedRule);
    if (replaceMatch != null && replaceMatch.groupCount >= 2) {
      replaceRegex = replaceMatch.group(1) ?? '';
      replacement = replaceMatch.group(2) ?? '';
      replaceFirst = replaceMatch.group(3) == 'first';
      processedRule = processedRule.replaceAll(replacePattern, '');
      // 上游是按 '##' 切分取第 0/1/2 段、第 4 段存在即 replaceFirst。
      // 正则分支删掉 `##regex##replacement` 后，末尾多余的 '#' 会残留在
      // 选择器里（`.a@href##x##y###` → `.a@href###`），随后
      // `_processReplaceRegex` 再按 '##' 切分，就会把 replaceRegex 覆盖成 '#'，
      // 替换整个失效、选择器也带着脏字符。这里一并清掉并补上 replaceFirst。
      if (processedRule.endsWith('#')) {
        replaceFirst = true;
        processedRule = processedRule.replaceFirst(RegExp(r'#+$'), '');
      }
    }

    // 识别规则模式前缀（对齐原项目 SourceRule.init）
    if (mode == AnalyzeMode.defaultMode) {
      final lowerRule = processedRule.toLowerCase();
      // 上游 SourceRule.init 没有 '@webjs:' 前缀分支：该语法只在
      // AnalyzeRule.splitSourceRule 的 WebJS_PATTERN 里提取并以 Mode.WebJs
      // 构造，rule 本身不含前缀。这里保持与上游一致，不额外识别。
      if (lowerRule.startsWith('@js:')) {
        mode = AnalyzeMode.js;
        processedRule = processedRule.substring(4);
      } else if (lowerRule.startsWith('@json:')) {
        mode = AnalyzeMode.json;
        processedRule = processedRule.substring(6);
      } else if (lowerRule.startsWith('@xpath:')) {
        mode = AnalyzeMode.xpath;
        processedRule = processedRule.substring(7);
      } else if (lowerRule.startsWith('@css:')) {
        // 对齐原项目: ruleStr.startsWith("@CSS:", true) -> { mode = Mode.Default; ruleStr }
        // 保留 @CSS: 前缀不去除，仅设置模式为 Default
        mode = AnalyzeMode.defaultMode;
      } else if (lowerRule.startsWith('@regex:')) {
        mode = AnalyzeMode.regex;
        isExplicitRegex = true; // 见 [isExplicitRegex] 的说明
        processedRule = processedRule.substring(7);
      } else if (lowerRule.startsWith('@@')) {
        // 对齐原项目: ruleStr.startsWith("@@") -> Default, substring(2)
        mode = AnalyzeMode.defaultMode;
        processedRule = processedRule.substring(2);
      } else if (_isJSON ||
          processedRule.startsWith('\$.') ||
          processedRule.startsWith('\$[')) {
        // 对齐原项目: isJSON || ruleStr.startsWith("$.") || ruleStr.startsWith("$[")
        mode = AnalyzeMode.json;
      } else if (processedRule.startsWith('/')) {
        // 对齐原项目: XPath特征很明显,无需配置单独的识别标头
        mode = AnalyzeMode.xpath;
      }
    }

    // 预解析 @get:{} 和 {{}} 表达式
    _parseEvalExpressions(processedRule);

    rule = processedRule.trim();
  }

  /// 补充规则（处理@get:{}和{{}}变量替换）
  /// 同步方法 - 对齐原项目 fun makeUpRule(result: Any?)
  ///
  /// 对齐原项目: 使用倒序遍历 + insert(0, ...) 头插，最终结果为正序
  void makeUpRule(dynamic result) {
    if (_ruleParam.isEmpty) {
      // 没有需要替换的表达式，直接处理正则
      _processReplaceRegex();
      return;
    }

    // 对齐原项目: 使用 List + insert(0, ...) 头插，等价于 Android StringBuilder.insert(0, ...)
    final infoVal = <String>[];

    // 倒序遍历 ruleParam
    for (int i = _ruleParam.length - 1; i >= 0; i--) {
      final regType = _ruleType[i];

      if (regType > _defaultRuleType) {
        // 正则分组引用 $1, $2...
        //
        // 对齐原项目 SourceRule.makeUpRule 的这一支（旧版 AnalyzeRule.kt:666-675、
        // LegadoTeam 版 L783-792，两份完全一致）——原项目只认 List，
        // 且四种边界行为各不相同，别再按「差不多」合并：
        //   result 是 List 且下标有效且元素非 null -> 插入该元素
        //   result 是 List 且下标有效但元素为 null -> 插回字面量 $N
        //   result 是 List 但下标越界             -> 什么都不插
        //   result 不是 List（含 String）          -> 插回字面量 $N
        // 早期这里多写了一个 `result is String -> split('##')` 分支，
        // 两份 legado 源码都没有，已删除。
        if (result is List) {
          if (result.length > regType) {
            infoVal.insert(0, result[regType]?.toString() ?? _ruleParam[i]);
          }
        } else {
          infoVal.insert(0, _ruleParam[i]);
        }
      } else if (regType == _jsRuleType) {
        // JS 表达式 {{...}}
        if (_isRule(_ruleParam[i])) {
          // 如果是规则，递归解析
          final ruleList = _analyzer.getOrCreateSingleSourceRule(_ruleParam[i]);
          if (ruleList.isNotEmpty) {
            final value = _analyzer.getStringFromRules(ruleList);
            infoVal.insert(0, value);
          }
        } else {
          // 执行 JS 代码
          try {
            final jsResult = _analyzer.evalJS(_ruleParam[i], result);
            if (jsResult != null) {
              if (jsResult is num && jsResult % 1.0 == 0) {
                infoVal.insert(0, jsResult.toInt().toString());
              } else {
                infoVal.insert(0, jsResult.toString());
              }
            }
          } catch (e) {
            // JS执行错误，跳过
          }
        }
      } else if (regType == _getRuleType) {
        // @get:{key} 变量
        final value = _analyzer.get(_ruleParam[i]);
        infoVal.insert(0, value);
      } else {
        // 默认：直接插入文本
        infoVal.insert(0, _ruleParam[i]);
      }
    }

    // 用替换后的值重建 rule
    rule = infoVal.join();

    // 处理 ##regex##replacement
    _processReplaceRegex();
  }

  /// 补充规则（异步版本 - 支持ajax/webView等异步操作）
  ///
  /// 对应同步方法 makeUpRule，当规则中包含 {{js}} 表达式且
  /// JS 代码可能包含 ajax/webView 等异步调用时，必须使用此异步版本
  ///
  /// 对齐原项目: 使用倒序遍历 + insert(0, ...) 头插，最终结果为正序
  Future<void> makeUpRuleAsync(dynamic result) async {
    if (_ruleParam.isEmpty) {
      // 没有需要替换的表达式，直接处理正则
      _processReplaceRegex();
      return;
    }

    // 对齐原项目: 使用 List + insert(0, ...) 头插，等价于 Android StringBuilder.insert(0, ...)
    final infoVal = <String>[];

    // 倒序遍历 ruleParam
    for (int i = _ruleParam.length - 1; i >= 0; i--) {
      final regType = _ruleType[i];

      if (regType > _defaultRuleType) {
        // 正则分组引用 $1, $2...
        //
        // 对齐原项目 SourceRule.makeUpRule 的这一支（旧版 AnalyzeRule.kt:666-675、
        // LegadoTeam 版 L783-792，两份完全一致）——原项目只认 List，
        // 且四种边界行为各不相同，别再按「差不多」合并：
        //   result 是 List 且下标有效且元素非 null -> 插入该元素
        //   result 是 List 且下标有效但元素为 null -> 插回字面量 $N
        //   result 是 List 但下标越界             -> 什么都不插
        //   result 不是 List（含 String）          -> 插回字面量 $N
        // 早期这里多写了一个 `result is String -> split('##')` 分支，
        // 两份 legado 源码都没有，已删除。
        if (result is List) {
          if (result.length > regType) {
            infoVal.insert(0, result[regType]?.toString() ?? _ruleParam[i]);
          }
        } else {
          infoVal.insert(0, _ruleParam[i]);
        }
      } else if (regType == _jsRuleType) {
        // JS 表达式 {{...}}
        if (_isRule(_ruleParam[i])) {
          // 如果是规则，递归解析（异步）
          final ruleList = _analyzer.getOrCreateSingleSourceRule(_ruleParam[i]);
          if (ruleList.isNotEmpty) {
            final value = await _analyzer.getStringFromRulesAsync(ruleList);
            infoVal.insert(0, value);
          }
        } else {
          // 执行 JS 代码（异步）
          try {
            final jsResult = await _analyzer.evalJSAsync(
              _ruleParam[i],
              result: result,
            );
            if (jsResult != null) {
              if (jsResult is num && jsResult % 1.0 == 0) {
                infoVal.insert(0, jsResult.toInt().toString());
              } else {
                infoVal.insert(0, jsResult.toString());
              }
            }
          } catch (e) {
            // JS执行错误，跳过
          }
        }
      } else if (regType == _getRuleType) {
        // @get:{key} 变量
        final value = _analyzer.get(_ruleParam[i]);
        infoVal.insert(0, value);
      } else {
        // 默认：直接插入文本
        infoVal.insert(0, _ruleParam[i]);
      }
    }

    // 用替换后的值重建 rule
    rule = infoVal.join();

    // 处理 ##regex##replacement
    _processReplaceRegex();
  }

  /// 处理正则替换
  void _processReplaceRegex() {
    // 书单逐字段解析时这个方法会被反复调用；绝大多数规则没有 `##`，
    // 直接 trim 即可，避免每次都做一次字符串 split。
    if (!rule.contains('##')) {
      rule = rule.trim();
      return;
    }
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

  /// 预解析 @get:{} 和 {{}} 表达式，以及 $\d{1,2} 正则分组引用
  /// 对齐原项目 SourceRule.init 中的 evalMatcher + splitRegex 逻辑
  void _parseEvalExpressions(String ruleStr) {
    // 正则表达式：匹配 @get:{...} 或 {{...}}
    final evalPattern = _evalPattern;
    final matches = evalPattern.allMatches(ruleStr);

    if (matches.isEmpty) {
      // 没有 eval 表达式，直接处理整个字符串中的 $\d{1,2}
      _splitRegex(ruleStr);
      return;
    }

    var start = 0;
    for (final match in matches) {
      // 处理 eval 匹配之前的非 eval 部分
      if (match.start > start) {
        final tmp = ruleStr.substring(start, match.start);
        _splitRegex(tmp);
      }

      final tmp = match.group(0)!;

      if (tmp.toLowerCase().startsWith('@get:')) {
        // @get:{key}
        _ruleType.add(_getRuleType);
        _ruleParam.add(tmp.substring(6, tmp.length - 1));
      } else if (tmp.startsWith('{{')) {
        // {{expression}}
        _ruleType.add(_jsRuleType);
        _ruleParam.add(tmp.substring(2, tmp.length - 2));
      } else {
        // 其他情况，尝试 splitRegex
        _splitRegex(tmp);
      }

      start = match.end;
    }

    // 处理最后一个 eval 匹配之后的剩余部分
    if (ruleStr.length > start) {
      final tmp = ruleStr.substring(start);
      _splitRegex(tmp);
    }
  }

  /// 拆分 $\d{1,2} 正则分组引用
  /// 对齐原项目 SourceRule.splitRegex()
  static final RegExp _regexPattern = RegExp(r'\$\d{1,2}');

  // ==================== 规则解析正则（static final 避免每次构造时重复编译）====================

  /// @put:{"key":"value"} JSON 格式
  static final RegExp _putJsonPattern = RegExp(
    r'@put:\{[^}]+\}',
    caseSensitive: false,
  );

  /// @put:key=value 简单格式
  static final RegExp _putSimplePattern = RegExp(
    r'@put:(\w+)=([^&|]+)',
    caseSensitive: false,
  );

  /// ##regex##replacement 或 ##regex##replacement#first
  static final RegExp _replacePattern = RegExp(r'##([^#]*)##([^#]*)(?:#(first))?');

  /// @get:{...} 或 {{...}} 表达式
  static final RegExp _evalPattern = RegExp(
    r'@get:\{[^}]+\}|\{\{[\w\W]*?\}\}',
    caseSensitive: false,
  );

  void _splitRegex(String ruleStr) {
    var start = 0;
    // 只在第一个 ## 之前的部分查找 $\d{1,2}
    final ruleStrArray = ruleStr.split('##');
    final regexMatcher = _regexPattern.allMatches(ruleStrArray[0]);

    final matchList = regexMatcher.toList();
    if (matchList.isNotEmpty) {
      // 如果匹配到 $\d{1,2}，且当前模式不是 Js 或 Regex，则切换为 Regex 模式
      if (mode != AnalyzeMode.js && mode != AnalyzeMode.regex) {
        mode = AnalyzeMode.regex;
      }

      for (final match in matchList) {
        if (match.start > start) {
          final tmp = ruleStr.substring(start, match.start);
          _ruleType.add(_defaultRuleType);
          _ruleParam.add(tmp);
        }
        final tmp = match.group(0)!;
        _ruleType.add(int.parse(tmp.substring(1))); // $1 -> 1, $2 -> 2
        _ruleParam.add(tmp);
        start = match.end;
      }
    }

    if (ruleStr.length > start) {
      final tmp = ruleStr.substring(start);
      _ruleType.add(_defaultRuleType);
      _ruleParam.add(tmp);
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
    final dynamic result = const JsonDecoder().convert(jsonStr);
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
