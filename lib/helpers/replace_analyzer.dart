/// 替换规则分析器 - 对应原 Android 项目的 help/ReplaceAnalyzer.kt
///
/// 用于解析和验证替换规则（JSON格式）
library;

import '../utils/json_extensions.dart';
import '../data/entities/replace_rule.dart';
import '../exceptions/no_stack_trace_exception.dart';

/// 替换规则分析器
class ReplaceAnalyzer {
  /// 从 JSON 字符串解析替换规则列表
  ///
  /// [json] JSON 字符串
  ///
  /// 返回：替换规则列表
  static Result<List<ReplaceRule>> jsonToReplaceRules(String json) {
    try {
      // 使用 JsonExtensions.parseJsonList()
      final parsed = JsonExtensions.parseJsonList(json);
      if (parsed == null) {
        return Result.error('JSON 格式错误：期望数组');
      }

      final replaceRules = <ReplaceRule>[];

      for (final item in parsed) {
        // 使用 JsonExtensions.encode() 重新编码
        final jsonStr = JsonExtensions.encodeCompact(item);
        final result = jsonToReplaceRule(jsonStr);

        if (result.isSuccess) {
          final rule = result.value!;
          if (_isValid(rule)) {
            replaceRules.add(rule);
          }
        }
      }

      return Result.success(replaceRules);
    } catch (e) {
      return Result.error('解析失败: $e');
    }
  }

  /// 从 JSON 字符串解析单个替换规则
  ///
  /// [json] JSON 字符串
  ///
  /// 返回：替换规则
  static Result<ReplaceRule> jsonToReplaceRule(String json) {
    try {
      // 使用 trim() 处理空值
      final trimmedJson = json.trim();
      if (trimmedJson.isEmpty) {
        return Result.error('JSON 为空');
      }

      // 使用 JsonExtensions.parseJson()
      final parsed = JsonExtensions.parseJson(trimmedJson);
      if (parsed == null) {
        return Result.error('JSON 格式错误：期望对象');
      }

      // 尝试直接解析为 ReplaceRule
      if (parsed.containsKey('pattern') &&
          parsed['pattern'] is String &&
          (parsed['pattern'] as String).isNotEmpty) {
        final rule = ReplaceRule.fromJson(parsed);
        return Result.success(rule);
      }

      // 兼容旧格式 - 使用 JsonExtensions.getString/getInt/getBool
      final rule = ReplaceRule();
      rule.id = JsonExtensions.getInt(
        parsed,
        'id',
        defaultValue: DateTime.now().millisecondsSinceEpoch,
      );
      rule.pattern = JsonExtensions.getString(parsed, 'regex');

      if (rule.pattern.isEmpty) {
        throw const NoStackTraceException('格式不对：pattern 不能为空');
      }

      rule.name = JsonExtensions.getString(parsed, 'replaceSummary');
      rule.replacement = JsonExtensions.getString(parsed, 'replacement');
      rule.isRegex = JsonExtensions.getBool(
        parsed,
        'isRegex',
        defaultValue: true,
      );
      rule.scope = JsonExtensions.getString(parsed, 'useTo');
      rule.isEnabled = JsonExtensions.getBool(
        parsed,
        'enable',
        defaultValue: true,
      );
      rule.order = JsonExtensions.getInt(parsed, 'serialNumber');

      return Result.success(rule);
    } catch (e) {
      return Result.error('解析失败: $e');
    }
  }

  /// 验证替换规则是否有效
  static bool _isValid(ReplaceRule rule) {
    return rule.pattern.isNotEmpty;
  }
}

/// 结果封装类
class Result<T> {
  final T? value;
  final String? error;
  final bool isSuccess;

  Result._({this.value, this.error, required this.isSuccess});

  factory Result.success(T value) {
    return Result._(value: value, isSuccess: true);
  }

  factory Result.error(String message) {
    return Result._(error: message, isSuccess: false);
  }

  /// 获取值或抛出异常
  T getOrThrow() {
    if (!isSuccess) {
      throw NoStackTraceException(error ?? '未知错误');
    }
    return value!;
  }

  /// 获取值或默认值
  T getOrElse(T defaultValue) {
    return isSuccess ? value! : defaultValue;
  }

  @override
  String toString() {
    if (isSuccess) {
      return 'Result.success($value)';
    } else {
      return 'Result.error($error)';
    }
  }
}
