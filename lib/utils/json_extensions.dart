import 'dart:convert';
import 'result.dart'; // Result

/// JSON 扩展工具类 - 对应原 Android 项目的 GsonExtensions.kt
///
/// 统一的 JSON 处理入口，封装了：
/// - dart:convert 的基础功能
/// - json_serializable 的序列化辅助
/// - 动态 JSON 解析和安全取值
/// - JSON 格式化、验证等工具功能
///
/// 使用本类后，只需导入这一个文件即可处理所有 JSON 相关操作
class JsonExtensions {
  // ==================== 基础编码/解码（封装 dart:convert）====================

  /// 将对象编码为 JSON 字符串
  /// [pretty] 是否美化输出（带缩进）
  static String encode(Object? object, {bool pretty = false}) {
    if (object == null) return 'null';
    try {
      if (pretty) {
        return const JsonEncoder.withIndent('  ').convert(object);
      }
      return json.encode(object);
    } catch (e) {
      return '';
    }
  }

  /// 将对象编码为 JSON 字符串（紧凑格式）
  static String encodeCompact(Object? object) => encode(object, pretty: false);

  /// 将对象编码为 JSON 字符串（美化格式）
  static String encodePretty(Object? object) => encode(object, pretty: true);

  /// 解码 JSON 字符串为动态对象
  static dynamic decode(String source) {
    if (source.isEmpty) return null;
    try {
      return json.decode(source);
    } catch (e) {
      return null;
    }
  }

  // ==================== 动态 JSON 解析 ====================

  /// 将 JSON 字符串解析为 Map（用于动态 JSON）
  static Map<String, dynamic>? parseJson(String jsonString) {
    if (jsonString.isEmpty) return null;
    try {
      final result = json.decode(jsonString);
      if (result is Map<String, dynamic>) {
        return result;
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  /// 将 JSON 字符串解析为 List（用于动态 JSON）
  static List<dynamic>? parseJsonList(String jsonString) {
    if (jsonString.isEmpty) return null;
    try {
      final result = json.decode(jsonString);
      if (result is List) {
        return result;
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  /// 安全获取字符串值
  static String getString(
    Map<String, dynamic> json,
    String key, {
    String defaultValue = '',
  }) {
    final value = json[key];
    if (value == null) return defaultValue;
    return value.toString();
  }

  /// 安全获取整数值
  static int getInt(
    Map<String, dynamic> json,
    String key, {
    int defaultValue = 0,
  }) {
    final value = json[key];
    if (value == null) return defaultValue;
    if (value is int) return value;
    if (value is double) return value.toInt();
    if (value is String) return int.tryParse(value) ?? defaultValue;
    return defaultValue;
  }

  /// 安全获取双精度浮点数值
  static double getDouble(
    Map<String, dynamic> json,
    String key, {
    double defaultValue = 0.0,
  }) {
    final value = json[key];
    if (value == null) return defaultValue;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? defaultValue;
    return defaultValue;
  }

  /// 安全获取布尔值
  static bool getBool(
    Map<String, dynamic> json,
    String key, {
    bool defaultValue = false,
  }) {
    final value = json[key];
    if (value == null) return defaultValue;
    if (value is bool) return value;
    if (value is int) return value != 0;
    if (value is String) {
      return value.toLowerCase() == 'true' || value == '1';
    }
    return defaultValue;
  }

  /// 安全获取嵌套 Map
  static Map<String, dynamic>? getMap(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is Map<String, dynamic>) {
      return value;
    }
    if (value is Map) {
      return Map<String, dynamic>.from(value);
    }
    return null;
  }

  /// 安全获取嵌套 List
  static List<dynamic>? getList(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is List) {
      return value;
    }
    return null;
  }

  /// 检查 JSON 中是否包含某个键
  static bool hasKey(Map<String, dynamic> json, String key) {
    return json.containsKey(key) && json[key] != null;
  }

  /// 深度合并两个 JSON 对象（递归合并嵌套对象）
  /// 用于合并用户配置和默认配置
  static Map<String, dynamic> deepMergeJson(
    Map<String, dynamic> base,
    Map<String, dynamic> override,
  ) {
    final result = Map<String, dynamic>.from(base);

    for (final entry in override.entries) {
      final key = entry.key;
      final newValue = entry.value;

      if (result.containsKey(key)) {
        final existingValue = result[key];

        // 如果两个值都是 Map，递归合并
        if (existingValue is Map<String, dynamic> &&
            newValue is Map<String, dynamic>) {
          result[key] = deepMergeJson(existingValue, newValue);
        } else {
          result[key] = newValue;
        }
      } else {
        result[key] = newValue;
      }
    }

    return result;
  }

  /// 从 JSON 中提取指定路径的值（支持点号分隔的路径）
  static dynamic getValueByPath(Map<String, dynamic> json, String path) {
    final keys = path.split('.');
    dynamic current = json;

    for (final key in keys) {
      if (current is Map<String, dynamic>) {
        current = current[key];
        if (current == null) return null;
      } else {
        return null;
      }
    }

    return current;
  }

  /// 验证 JSON 字符串格式是否正确
  static bool isValidJson(String jsonString) {
    if (jsonString.isEmpty) return false;
    try {
      json.decode(jsonString);
      return true;
    } catch (e) {
      return false;
    }
  }

  /// 严格解析 JSON 数组（对应原项目 GSONStrict.fromJsonArray）
  ///
  /// [json] JSON 字符串
  ///
  /// 返回: Result< List< dynamic > >，如果解析失败或包含 null 元素则返回错误
  ///
  /// 对应原项目: GsonExtensions.kt Line 70-85
  static Result<List<dynamic>> fromJsonArrayStrict(String? json) {
    if (json == null || json.isEmpty) {
      return Result.error('解析字符串为空');
    }

    try {
      final decoded = jsonDecode(json);
      if (decoded is! List) {
        return Result.error('JSON 不是数组格式');
      }

      // 检查是否包含 null 元素（对应原项目 Line 77-81）
      if (decoded.contains(null)) {
        return Result.error('列表不能存在null元素，可能是json格式错误，通常为列表存在多余的逗号所致');
      }

      return Result.success(decoded);
    } catch (e) {
      return Result.error('JSON 解析失败: $e');
    }
  }

  /// 严格解析 JSON 对象
  ///
  /// [json] JSON 字符串
  ///
  /// 返回: Result< Map < String, dynamic > >，如果解析失败则返回错误
  static Result<Map<String, dynamic>> fromJsonObjectStrict(String? json) {
    if (json == null || json.isEmpty) {
      return Result.error('解析字符串为空');
    }

    try {
      final decoded = jsonDecode(json);
      if (decoded is! Map<String, dynamic>) {
        return Result.error('JSON 不是对象格式');
      }

      return Result.success(decoded);
    } catch (e) {
      return Result.error('JSON 解析失败: $e');
    }
  }

  /// 格式化 JSON 字符串（美化输出，用于调试）
  static String formatJson(String jsonString) {
    try {
      final decoded = json.decode(jsonString);
      return const JsonEncoder.withIndent('  ').convert(decoded);
    } catch (e) {
      return jsonString;
    }
  }

  /// 压缩 JSON 字符串（移除空白，用于传输）
  static String minifyJson(String jsonString) {
    try {
      final decoded = json.decode(jsonString);
      return const JsonEncoder().convert(decoded);
    } catch (e) {
      return jsonString;
    }
  }

  /// 将 JSON 转换为查询参数字符串
  static String toJsonQuery(Map<String, dynamic> json) {
    final pairs = <String>[];
    json.forEach((key, value) {
      if (value != null) {
        pairs.add(
          '${Uri.encodeComponent(key)}=${Uri.encodeComponent(value.toString())}',
        );
      }
    });
    return pairs.join('&');
  }

  /// 从查询参数字符串解析为 JSON
  static Map<String, String> fromJsonQuery(String query) {
    final result = <String, String>{};
    if (query.isEmpty) return result;

    final pairs = query.split('&');
    for (final pair in pairs) {
      final parts = pair.split('=');
      if (parts.length == 2) {
        result[Uri.decodeComponent(parts[0])] = Uri.decodeComponent(parts[1]);
      }
    }

    return result;
  }
}

/// Object 扩展 - 便捷 JSON 编码
extension JsonEncodeExtension on Object? {
  /// 编码为 JSON 字符串（紧凑）
  String toJson() => JsonExtensions.encodeCompact(this);

  /// 编码为 JSON 字符串（美化）
  String toJsonPretty() => JsonExtensions.encodePretty(this);
}

/// String 扩展 - 便捷 JSON 解码和工具
extension JsonStringExtension on String {
  /// 解码 JSON 字符串
  dynamic decodeJson() => JsonExtensions.decode(this);

  /// 解析为 JSON Map（用于动态 JSON）
  Map<String, dynamic>? toJsonMap() => JsonExtensions.parseJson(this);

  /// 解析为 JSON List（用于动态 JSON）
  List<dynamic>? toJsonList() => JsonExtensions.parseJsonList(this);

  /// 验证是否为有效 JSON
  bool get isValidJson => JsonExtensions.isValidJson(this);

  /// 格式化 JSON（用于调试）
  String formatJson() => JsonExtensions.formatJson(this);

  /// 压缩 JSON（用于传输）
  String minifyJson() => JsonExtensions.minifyJson(this);
}
