/// 书源配置 - 对应原项目的 help/config/SourceConfig.kt
///
/// 功能：
/// - 书源评分管理
/// - 书籍评分管理
/// - 书源数据清理
library;

import 'package:shared_preferences/shared_preferences.dart';

/// 书源配置类（单例）
class SourceConfig {
  /// 单例实例
  static final SourceConfig _instance = SourceConfig._internal();

  factory SourceConfig() => _instance;

  SourceConfig._internal();

  /// SharedPreferences实例
  static SharedPreferences? _prefs;

  /// 初始化（必须在应用启动时调用）
  static Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  /// 获取SharedPreferences实例
  static SharedPreferences get prefs {
    if (_prefs == null) {
      throw Exception('SourceConfig未初始化，请先调用init()');
    }
    return _prefs!;
  }

  /// 设置书籍评分
  ///
  /// [origin] 书源标识
  /// [name] 书籍名称
  /// [author] 作者
  /// [score] 评分
  static void setBookScore(
    String origin,
    String name,
    String author,
    int score,
  ) {
    final preScore = getBookScore(origin, name, author);
    var newScore = score;

    // 如果已有评分，计算差值
    if (preScore != 0) {
      newScore = score - preScore;
    }

    // 更新书源总评分
    final sourceScore = getSourceScore(origin);
    prefs.setInt(origin, sourceScore + newScore);

    // 更新书籍评分
    prefs.setInt('${origin}_${name}_$author', score);
  }

  /// 获取书籍评分
  ///
  /// [origin] 书源标识
  /// [name] 书籍名称
  /// [author] 作者
  ///
  /// 返回: 评分
  static int getBookScore(String origin, String name, String author) {
    return prefs.getInt('${origin}_${name}_$author') ?? 0;
  }

  /// 获取书源总评分
  ///
  /// [origin] 书源标识
  ///
  /// 返回: 总评分
  static int getSourceScore(String origin) {
    return prefs.getInt(origin) ?? 0;
  }

  /// 移除书源及其所有相关数据
  ///
  /// [origin] 书源标识
  static void removeSource(String origin) {
    // 获取所有以origin开头的键
    final keysToRemove = prefs
        .getKeys()
        .where((key) => key.startsWith(origin))
        .toList();

    // 批量删除
    for (final key in keysToRemove) {
      prefs.remove(key);
    }
  }
}
