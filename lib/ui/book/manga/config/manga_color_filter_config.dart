import 'dart:convert';

/// 漫画颜色滤镜配置 - 对应原项目 MangaColorFilterConfig.kt
///
/// 实现功能：
/// - RGBA 颜色通道调整（0-255）
/// - 亮度调整（l: 0-255）
/// - JSON 序列化/反序列化
class MangaColorFilterConfig {
  /// 红色通道（0-255）
  int r;

  /// 绿色通道（0-255）
  int g;

  /// 蓝色通道（0-255）
  int b;

  /// Alpha 通道（0-255）
  int a;

  /// 亮度（0-255）
  int l;

  MangaColorFilterConfig({
    this.r = 0,
    this.g = 0,
    this.b = 0,
    this.a = 0,
    this.l = 0,
  });

  /// 转换为 JSON
  String toJson() {
    if (r == 0 && g == 0 && b == 0 && a == 0 && l == 0) {
      return '';
    }
    return jsonEncode({'r': r, 'g': g, 'b': b, 'a': a, 'l': l});
  }

  /// 从 JSON 创建
  factory MangaColorFilterConfig.fromJson(String json) {
    if (json.isEmpty) {
      return MangaColorFilterConfig();
    }
    try {
      final Map<String, dynamic> data = jsonDecode(json);
      return MangaColorFilterConfig(
        r: data['r'] ?? 0,
        g: data['g'] ?? 0,
        b: data['b'] ?? 0,
        a: data['a'] ?? 0,
        l: data['l'] ?? 0,
      );
    } catch (e) {
      return MangaColorFilterConfig();
    }
  }
}
