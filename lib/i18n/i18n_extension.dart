/// 国际化扩展 - 为 BuildContext 添加 i18n 方法
///
/// 对应原项目：R.string.xxx
///
/// 使用方式：
/// ```dart
/// // 在 Widget 中获取翻译
/// context.i18n('app_name')  // "阅读" (zh) 或 "Legado" (en)
///
/// // 格式化字符串
/// context.i18nFormat('version_name', ['3.0'])
/// ```
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_localization/flutter_localization.dart';

/// 国际化扩展 - 为 BuildContext 添加 i18n 方法
extension I18nExtension on BuildContext {
  /// 获取翻译字符串
  ///
  /// [key] 字符串资源的 key（如 'app_name'）
  /// 返回：翻译后的字符串，如果不存在则返回 key 本身
  String i18n(String key) {
    try {
      // 使用 FlutterLocalization 提供的 getString 扩展方法
      // 这个方法支持 Map Data 和 JSON Asset 两种方式
      return key.getString(this);
    } catch (e) {
      return key;
    }
  }

  /// 格式化字符串
  ///
  /// [key] 字符串资源的 key
  /// [args] 参数列表
  /// 返回：格式化后的字符串
  String i18nFormat(String key, List<dynamic> args) {
    String result = i18n(key);
    for (int i = 0; i < args.length; i++) {
      result = result.replaceFirst('%s', args[i].toString());
    }
    return result;
  }
}

/// 全局辅助函数：在非 Widget 环境中获取翻译
///
/// 注意：这个方法只能在 flutter_localization 初始化后使用
/// 推荐在 Widget 中使用 context.i18n() 而不是这个全局函数
String getI18n(String key) {
  try {
    // 由于没有 context，我们只能返回 key
    // TODO: 找到更好的方式支持非 Widget 环境的国际化
    return key;
  } catch (e) {
    return key;
  }
}
