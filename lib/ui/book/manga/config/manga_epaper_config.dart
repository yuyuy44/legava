/// 漫画电子墨水模式配置 - 对应原项目 MangaEpaperDialog.kt
///
/// 实现功能：
/// - 墨水屏模式开关
/// - 二值化阈值调整（0.0-1.0）
/// - 抖动算法选择
class MangaEpaperConfig {
  /// 是否启用墨水屏模式
  bool enabled;

  /// 二值化阈值（0.0-1.0）
  double threshold;

  /// 是否启用抖动算法
  bool dithering;

  MangaEpaperConfig({
    this.enabled = false,
    this.threshold = 0.5,
    this.dithering = false,
  });

  /// 转换为 JSON
  Map<String, dynamic> toJson() {
    return {'enabled': enabled, 'threshold': threshold, 'dithering': dithering};
  }

  /// 从 JSON 创建
  factory MangaEpaperConfig.fromJson(Map<String, dynamic> json) {
    return MangaEpaperConfig(
      enabled: json['enabled'] ?? false,
      threshold: json['threshold']?.toDouble() ?? 0.5,
      dithering: json['dithering'] ?? false,
    );
  }
}
