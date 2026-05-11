/// 规则数据 Mixin
///
/// 对应原项目: model/analyzeRule/RuleDataInterface.kt
library;

/// 规则数据 Mixin
///
/// 定义获取规则和源数据的标准接口
mixin RuleDataInterface {
  /// 变量映射表（对应原项目 Line 5）
  Map<String, String> get variableMap;

  /// 保存变量（对应原项目 Line 7-28）
  ///
  /// 根据 value 长度决定存储位置：
  /// - value == null: 从 variableMap 和 bigVariable 中移除
  /// - value.length < 10000: 存入 variableMap
  /// - value.length >= 10000: 存入 bigVariable
  bool putVariable(String key, String? value);

  /// 保存大变量（对应原项目 Line 30）
  void putBigVariable(String key, String? value);

  /// 获取变量（对应原项目 Line 32-34）
  ///
  /// 优先从 variableMap 获取，如果没有则从 bigVariable 获取
  String getVariable(String key);

  /// 获取大变量（对应原项目 Line 36）
  String? getBigVariable(String key);
}
