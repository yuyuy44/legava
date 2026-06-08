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
}
