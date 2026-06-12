import 'dart:convert';

/// JSON 工具类（对应原项目 GSON）
///
/// 提供统一的 JSON 序列化和反序列化方法
class JsonUtils {
  /// 从 JSON 字符串解析对象
  ///
  /// 对应原项目: `GSON.fromJsonObject<T>(json).getOrNull()`
  static T? fromJson<T>(
    String? json,
    T Function(Map<String, dynamic>) fromJsonFunc,
  ) {
    if (json == null || json.isEmpty) {
      return null;
    }

    try {
      final map = jsonDecode(json) as Map<String, dynamic>;
      return fromJsonFunc(map);
    } catch (e) {
      return null;
    }
  }

  /// 从 JSON 字符串解析对象列表
  ///
  /// 对应原项目: `GSON.fromJsonArray<T>(json).getOrNull()`
  static List<T>? fromJsonList<T>(
    String? json,
    T Function(Map<String, dynamic>) fromJsonFunc,
  ) {
    if (json == null || json.isEmpty) {
      return null;
    }

    try {
      final list = jsonDecode(json) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map((item) => fromJsonFunc(item))
          .toList();
    } catch (e) {
      return null;
    }
  }

  /// 将对象转换为 JSON 字符串
  ///
  /// 对应原项目: GSON.toJson(obj)
  static String toJson(dynamic obj) {
    return jsonEncode(obj);
  }

  /// 将对象转换为格式化的 JSON 字符串
  static String toJsonPretty(dynamic obj) {
    return JsonEncoder.withIndent('  ').convert(obj);
  }

  /// 将 JSON Map 的 camelCase 键名转换为 snake_case（递归处理嵌套 Map）
  ///
  /// 原项目（Android）使用 GSON，字段名直接映射为 camelCase JSON 键名。
  /// Flutter 项目使用 json_serializable，默认生成 snake_case 键名。
  /// 此方法在反序列化前将 camelCase 键名转为 snake_case，
  /// 使 Flutter 代码能兼容原项目的标准 JSON 格式。
  ///
  /// 例如: {"sourceUrl": "..."} -> {"source_url": "..."}
  static Map<String, dynamic> camelToSnakeKeys(Map<String, dynamic> json) {
    final result = <String, dynamic>{};
    for (final entry in json.entries) {
      final snakeKey = _camelToSnake(entry.key);
      final value = entry.value;

      // 递归处理嵌套 Map
      dynamic convertedValue;
      if (value is Map<String, dynamic>) {
        convertedValue = camelToSnakeKeys(value);
      } else if (value is List) {
        convertedValue = value.map((item) {
          if (item is Map<String, dynamic>) {
            return camelToSnakeKeys(item);
          }
          return item;
        }).toList();
      } else {
        convertedValue = value;
      }

      // 如果 snake_case 键已存在，优先保留已有的（避免覆盖数据库格式数据）
      if (!json.containsKey(snakeKey) || snakeKey == entry.key) {
        result[snakeKey] = convertedValue;
      } else {
        result[entry.key] = convertedValue;
      }
    }
    return result;
  }

  /// 将 camelCase 字符串转换为 snake_case
  ///
  /// 例如: "sourceUrl" -> "source_url", "ruleArticles" -> "rule_articles"
  static String _camelToSnake(String input) {
    if (input.isEmpty) return input;
    final buffer = StringBuffer();
    for (var i = 0; i < input.length; i++) {
      final char = input[i];
      if (char.toUpperCase() == char && char.toLowerCase() != char) {
        // 大写字母
        if (i > 0) buffer.write('_');
        buffer.write(char.toLowerCase());
      } else {
        buffer.write(char);
      }
    }
    return buffer.toString();
  }

  /// 将 JSON Map 的 snake_case 键名转换为 camelCase（递归处理嵌套 Map）
  ///
  /// Web API 返回给 Vue 前端时，需要使用 camelCase 格式（与原项目 GSON 默认输出一致）。
  /// Flutter 项目的 toJson() 生成 snake_case 键名，此方法将其转为 camelCase。
  ///
  /// 对齐原项目 GSON 默认行为：跳过 null 值字段（GSON 默认不序列化 null）。
  /// Vue 前端的 el-input 组件期望 modelValue 为 string，收到 null 会导致绑定异常。
  ///
  /// 例如: {"book_url": "...", "book_group": null} -> {"bookUrl": "..."}
  static Map<String, dynamic> snakeToCamelKeys(Map<String, dynamic> json) {
    final result = <String, dynamic>{};
    for (final entry in json.entries) {
      // 对齐原项目 GSON 默认行为：跳过 null 值字段
      if (entry.value == null) continue;

      final camelKey = _snakeToCamel(entry.key);
      final value = entry.value;

      // 递归处理嵌套 Map
      dynamic convertedValue;
      if (value is Map<String, dynamic>) {
        convertedValue = snakeToCamelKeys(value);
      } else if (value is List) {
        convertedValue = value.map((item) {
          if (item is Map<String, dynamic>) {
            return snakeToCamelKeys(item);
          }
          return item;
        }).toList();
      } else {
        convertedValue = value;
      }

      result[camelKey] = convertedValue;
    }
    return result;
  }

  /// 将 snake_case 字符串转换为 camelCase
  ///
  /// 例如: "book_url" -> "bookUrl", "dur_chapter_title" -> "durChapterTitle"
  static String _snakeToCamel(String input) {
    if (input.isEmpty) return input;
    final buffer = StringBuffer();
    bool nextUpper = false;
    for (var i = 0; i < input.length; i++) {
      final char = input[i];
      if (char == '_') {
        nextUpper = true;
      } else if (nextUpper) {
        buffer.write(char.toUpperCase());
        nextUpper = false;
      } else {
        buffer.write(char);
      }
    }
    return buffer.toString();
  }
}
