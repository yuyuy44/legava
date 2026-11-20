/// JSONPath解析器
///
/// 使用json_path包来解析JSON数据
library;

import 'dart:collection';

import '../../utils/json_extensions.dart';
import 'package:json_path/json_path.dart';
import './rule_analyzer.dart';

/// JSONPath解析结果
class JsonPathResult {
  final List<dynamic> values;

  JsonPathResult(this.values);

  /// 获取字符串列表
  List<String> getStringList() {
    return values
        .map((v) => v.toString().trim())
        .where((s) => s.isNotEmpty)
        .toList();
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
  /// 编译后的路径缓存。
  ///
  /// 书单每个字段、每本书都会用同一批 JSONPath 规则；`JsonPath(path)`
  /// 每次构造都要重新解析表达式。缓存只存编译结果，不存查询结果，
  /// 因此不同 JSON 对象复用同一个实例是安全的。
  static const int _maxCompiledPaths = 256;
  static final LinkedHashMap<String, JsonPath> _compiledPaths =
      LinkedHashMap<String, JsonPath>();

  static JsonPath? _compiledPath(String path) {
    final cached = _compiledPaths[path];
    if (cached != null) return cached;
    try {
      final parsed = JsonPath(path);
      if (_compiledPaths.length >= _maxCompiledPaths) {
        _compiledPaths.remove(_compiledPaths.keys.first);
      }
      _compiledPaths[path] = parsed;
      return parsed;
    } catch (_) {
      return null;
    }
  }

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
        // JSON 解析失败
      }
    } else {
      _jsonObject = json;
    }
  }

  /// 归一化 JSONPath 写法
  ///
  /// 通配符的标准写法有两种：`$.*` 与 `$.[*]`，原项目（Jayway JsonPath）
  /// 两者都支持，但本项目使用的 json_path 包只识别 `.*`，
  /// 遇到 `$.[*]` 会静默匹配不到任何元素（不报错，直接返回空）。
  ///
  /// 实测：某订阅源的列表规则为 `<js>生成JSON</js>` + `$.[*]`，
  /// JS 部分产出正确的 JSON 数组，仅因 `[*]` 不被支持导致列表恒为 0。
  /// 故在查询前把 `[*]` 统一改写为 `.*`。
  static String _normalizePath(String jsonPath) {
    return jsonPath
        // $.[*] -> $.* , .a[*] -> .a.*
        .replaceAll('.[*]', '.*')
        // $[*] -> $.*（根数组通配）
        .replaceAll(r'$[*]', r'$.*')
        // 其余遗留形式，如 $['x'][*] -> $['x'].*
        .replaceAll('[*]', '.*');
  }

  /// 执行JSONPath查询
  ///
  /// 除底层库原生支持的写法外，还自行处理两类 Jayway 语法
  ///（底层不支持，会静默返回空）：
  /// - 聚合函数：length() size() min() max() avg() sum()
  /// - 正则过滤：[?(@.field =~ /regex/flags)]
  List<dynamic>? _getResult(String jsonPath) {
    if (_jsonObject == null) return null;

    final path = _normalizePath(jsonPath);

    // 聚合函数（Jayway 的 path function）
    final agg = _parseAggregateFunction(path);
    if (agg != null) {
      final values = _readValues(agg.base);
      if (values == null) return null;
      final r = agg.compute(values);
      return r == null ? null : [r];
    }

    // 正则过滤 =~
    if (path.contains('=~')) {
      return _regexFilter(path);
    }

    try {
      final parsed = _compiledPath(path);
      if (parsed == null) return null;
      final result = parsed.read(_jsonObject);
      return result.map((match) => match.value).toList();
    } catch (e) {
      return null;
    }
  }

  /// 用底层库读取路径，返回值列表
  List<dynamic>? _readValues(String path) {
    try {
      final parsed = _compiledPath(path);
      if (parsed == null) return null;
      return parsed.read(_jsonObject).map((m) => m.value).toList();
    } catch (e) {
      return null;
    }
  }

  /// 解析聚合函数，形如 `$.store.book.length()`
  _AggregateFn? _parseAggregateFunction(String path) {
    final m = RegExp(
      r'^(.*)\.(length|size|min|max|avg|sum)\(\)$',
    ).firstMatch(path.trim());
    if (m == null) return null;
    return _AggregateFn(m.group(1)!, m.group(2)!);
  }

  /// 处理正则过滤，形如 `$.[*][?(@.text =~ /Rees/i)]`
  List<dynamic>? _regexFilter(String path) {
    // 形如 ...[?( 条件 )]
    final m = RegExp(r'^(.*)\[\?\((.*)\)\]$').firstMatch(path.trim());
    if (m == null) return null;

    final base = m.group(1)!;
    final cond = m.group(2)!;

    // 解析 `字段名 =~ /正则/flags`
    final cm = RegExp(
      r'@\.([\w\-]+)\s*=~\s*/(.*?)/([a-zA-Z]*)',
    ).firstMatch(cond);
    if (cm == null) return null;

    final field = cm.group(1)!;
    final pattern = cm.group(2)!;
    final flags = cm.group(3) ?? '';
    RegExp re;
    try {
      re = RegExp(pattern, caseSensitive: !flags.contains('i'));
    } catch (e) {
      return null;
    }

    var values = _readValues(base.isEmpty ? r'$' : base);
    if (values == null) return null;

    // 路径直接命中数组时（如 $.store.book），底层会把它作为单个结果返回，
    // 需展开成元素列表再逐个过滤，否则一个都匹配不上。
    if (values.length == 1 && values.first is List) {
      values = (values.first as List).toList();
    }

    final out = <dynamic>[];
    for (final v in values) {
      if (v is Map) {
        final fv = v[field];
        if (fv != null && re.hasMatch(fv.toString())) out.add(v);
      }
    }
    return out;
  }

  /// 展开元素
  ///
  /// 确定路径（如 `$.data.books`）命中的是**整个数组**，只产生 1 个匹配；
  /// 而书源规则期望的是数组里的每一本书——原项目 Jayway 对确定路径
  /// 直接返回该数组，上层拿到的就是逐项。
  ///
  /// 若不展开：列表大小恒为 1，后续 `$.title` 之类的取字段规则作用在
  /// 整个数组上必然取不到值，表现为「书籍总数 0 / 没有发现书籍」。
  static List<dynamic> _flattenElements(List<dynamic> values) {
    final out = <dynamic>[];
    for (final v in values) {
      if (v is List) {
        out.addAll(v);
      } else {
        out.add(v);
      }
    }
    return out;
  }

  /// 获取元素列表
  List<dynamic>? getElements(String jsonPath) {
    if (jsonPath.isEmpty) return null;

    final ruleAnalyzer = RuleAnalyzer(jsonPath);
    final rules = ruleAnalyzer.splitRule(['&&', '||', '%%']);

    if (rules.length == 1) {
      final result = _getResult(rules[0]);
      if (result == null) return null;
      return _flattenElements(result);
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
  ///
  /// 对应原项目 AnalyzeByJSonPath.getStringList
  /// 单规则情况下会先尝试内嵌规则替换 {$.rule...}
  List<String> getStringList(String rule) {
    final result = <String>[];
    if (rule.isEmpty) return result;

    final ruleAnalyzer = RuleAnalyzer(rule, code: true); // 设置平衡组为代码平衡
    final rules = ruleAnalyzer.splitRule(['&&', '||', '%%']);

    if (rules.length == 1) {
      ruleAnalyzer.reSetPos(); // 将pos重置为0，复用解析器

      // 替换所有 {$.rule...} 内嵌规则
      //
      // 对齐上游 AnalyzeByJSonPath.kt:44 的默认 startStep=1：
      // consumeTo 停在 `{`，只跳过 `{` 本身，交给 fr 的是 `$.key`。
      // 传 2 会得到 `.key`（非法 JSONPath）→ 子规则恒失败、整条规则恒空。
      final st = ruleAnalyzer.innerRule(
        '{\$.',
        fr: (innerRule) => getString(innerRule),
      );

      if (st.isEmpty) {
        // st为空，表明无成功替换的内嵌规则，执行普通查询
        final values = _getResult(rule);
        if (values != null) {
          for (final value in values) {
            final text = value.toString().trim();
            if (text.isNotEmpty) {
              result.add(text);
            }
          }
        }
      } else {
        // 有内嵌规则替换结果
        result.add(st);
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

      // 替换内嵌规则（startStep 用上游默认值 1，理由见 getStringList）
      final result = ruleAnalyzer.innerRule(
        '{\$.',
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

/// JSONPath 聚合函数（Jayway 的 path function）
///
/// 底层 json_path 包不支持这类函数，会静默返回空，故自行实现。
class _AggregateFn {
  /// 函数前的路径部分
  final String base;

  /// 函数名
  final String name;

  _AggregateFn(this.base, this.name);

  dynamic compute(List<dynamic> values) {
    // length()/size()：取路径命中的数组长度（或命中数量）
    if (name == 'length' || name == 'size') {
      if (values.length == 1 && values.first is List) {
        return (values.first as List).length;
      }
      return values.length;
    }

    // 其余函数需先摊平成数值列表
    final nums = <num>[];
    void collect(dynamic v) {
      if (v is num) {
        nums.add(v);
      } else if (v is List) {
        for (final e in v) {
          collect(e);
        }
      }
    }

    collect(values.length == 1 ? values.first : values);
    if (nums.isEmpty) return null;

    switch (name) {
      case 'min':
        return nums.reduce((a, b) => a < b ? a : b);
      case 'max':
        return nums.reduce((a, b) => a > b ? a : b);
      case 'avg':
        return nums.reduce((a, b) => a + b) / nums.length;
      case 'sum':
        return nums.reduce((a, b) => a + b);
    }
    return null;
  }
}
