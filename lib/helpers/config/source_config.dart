/// 书源配置 - 对应原项目的 help/config/SourceConfig.kt
///
/// 功能：
/// - 书源评分管理
/// - 书籍评分管理
/// - 书源数据清理
///
/// 对应原项目: 原项目使用独立的 SharedPreferences 文件 "SourceConfig" 实现数据隔离。
/// Flutter 平台 shared_preferences 包不支持多文件隔离，此处通过统一键前缀模拟。
library;

import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';
import 'file_preferences.dart';

/// 书源配置类
/// 对应原项目 Kotlin object SourceConfig
class SourceConfig {
  /// SharedPreferences实例
  static SharedPreferences? _prefs;

  /// 初始化（必须在应用启动时调用）
  ///
  /// 桌面平台使用 [FilePreferences]，与 AppConfig 共用同一实例
  /// （数据随可执行文件目录走），避免配置落到 %APPDATA% 与
  /// 调试版/发布版共享。
  static Future<void> init() async {
    _prefs = FilePreferences.shouldUse
        ? await FilePreferences.create()
        : await SharedPreferences.getInstance();
  }

  /// 获取SharedPreferences实例
  static SharedPreferences get prefs {
    if (_prefs == null) {
      throw Exception('SourceConfig未初始化，请先调用init()');
    }
    return _prefs!;
  }

  /// 键前缀，用于隔离 SourceConfig 数据（对应原项目独立文件 "SourceConfig"）
  static const String _keyPrefix = 'SourceConfig.';

  /// 构建书源总评分键
  static String _sourceScoreKey(String origin) => '$_keyPrefix$origin';

  /// 构建书籍评分键
  static String _bookScoreKey(String origin, String name, String author) =>
      '$_keyPrefix${origin}_${name}_$author';

  /// 设置书籍评分
  ///
  /// 对应原项目: SourceConfig.kt Line 9-21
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
    unawaited(prefs.setInt(_sourceScoreKey(origin), sourceScore + newScore));

    // 更新书籍评分
    unawaited(prefs.setInt(_bookScoreKey(origin, name, author), score));
  }

  /// 获取书籍评分
  ///
  /// 对应原项目: SourceConfig.kt Line 23-25
  ///
  /// [origin] 书源标识
  /// [name] 书籍名称
  /// [author] 作者
  ///
  /// 返回: 评分
  static int getBookScore(String origin, String name, String author) {
    return prefs.getInt(_bookScoreKey(origin, name, author)) ?? 0;
  }

  /// 获取书源总评分
  ///
  /// 对应原项目: SourceConfig.kt Line 27-29
  ///
  /// [origin] 书源标识
  ///
  /// 返回: 总评分
  static int getSourceScore(String origin) {
    return prefs.getInt(_sourceScoreKey(origin)) ?? 0;
  }

  /// 移除书源及其所有相关数据
  ///
  /// 对应原项目: SourceConfig.kt Line 32-42
  ///
  /// 原项目使用独立 SharedPreferences 文件，此处通过键前缀隔离，
  /// 仅删除以 'SourceConfig.' 前缀开头且匹配 origin 的键，避免误删其它配置数据。
  ///
  /// [origin] 书源标识
  static void removeSource(String origin) {
    // 构建完整前缀，确保仅删除 SourceConfig 命名空间下的键
    final fullPrefix = '$_keyPrefix$origin';
    final keysToRemove = prefs
        .getKeys()
        .where((key) => key.startsWith(fullPrefix))
        .toList();

    // 批量删除
    for (final key in keysToRemove) {
      unawaited(prefs.remove(key));
    }
  }
}
