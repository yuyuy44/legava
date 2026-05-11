/// 规则数据
///
/// 对应原项目: model/analyzeRule/RuleData.kt
library;

import 'dart:convert'; // jsonEncode

import 'rule_data_interface.dart';

/// 规则数据封装类
///
/// 用于封装解析规则和源数据，支持变量存储
class RuleData with RuleDataInterface {
  /// 变量映射表（对应原项目 Line 7-9）
  @override
  final Map<String, String> variableMap = {};

  /// 大变量存储（用于存储长度 >= 10000 的变量）
  final Map<String, String> _bigVariableMap = {};

  /// 解析规则
  final String rule;

  /// 源数据（可以是String、Map、List等）
  final dynamic source;

  /// 构造函数
  RuleData(this.rule, this.source);

  /// 保存变量（对应原项目 Line 7-28）
  ///
  /// 根据 value 长度决定存储位置：
  /// - value == null: 从 variableMap 和 bigVariable 中移除
  /// - value.length < 10000: 存入 variableMap
  /// - value.length >= 10000: 存入 bigVariable
  @override
  bool putVariable(String key, String? value) {
    final keyExist = variableMap.containsKey(key);

    if (value == null) {
      // 从 variableMap 中移除
      variableMap.remove(key);
      // 从 bigVariable 中移除
      putBigVariable(key, null);
      return keyExist;
    } else if (value.length < 10000) {
      // 存入 variableMap
      putBigVariable(key, null); // 先清除 bigVariable
      variableMap[key] = value;
      return true;
    } else {
      // 存入 bigVariable
      variableMap.remove(key);
      putBigVariable(key, value);
      return keyExist;
    }
  }

  /// 保存大变量（对应原项目 Line 11-17）
  @override
  void putBigVariable(String key, String? value) {
    if (value == null) {
      _bigVariableMap.remove(key);
    } else {
      _bigVariableMap[key] = value;
    }
  }

  /// 获取变量（对应原项目 Line 32-34）
  ///
  /// 优先从 variableMap 获取，如果没有则从 bigVariable 获取
  @override
  String getVariable(String key) {
    return variableMap[key] ?? getBigVariable(key) ?? '';
  }

  /// 获取大变量（对应原项目 Line 19-21）
  @override
  String? getBigVariable(String key) {
    return _bigVariableMap[key];
  }

  /// 获取所有变量的 JSON 字符串（对应原项目 Line 23-28）
  ///
  /// 用于传递给 Book/SearchBook 构造函数
  String? getAllVariablesAsJson() {
    if (variableMap.isEmpty && _bigVariableMap.isEmpty) {
      return null;
    }

    // 合并两个 map
    final allVariables = <String, String>{};
    allVariables.addAll(variableMap);
    allVariables.addAll(_bigVariableMap);

    return jsonEncode(allVariables);
  }

  /// 复制并修改
  RuleData copyWith({String? rule, dynamic source}) {
    final newRuleData = RuleData(rule ?? this.rule, source ?? this.source);

    // 复制 variableMap
    newRuleData.variableMap.addAll(variableMap);
    newRuleData._bigVariableMap.addAll(_bigVariableMap);

    return newRuleData;
  }

  @override
  String toString() {
    return 'RuleData(rule: $rule, source: ${source.runtimeType}, variables: ${variableMap.length})';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is RuleData && other.rule == rule && other.source == source;
  }

  @override
  int get hashCode => rule.hashCode ^ source.hashCode;
}
