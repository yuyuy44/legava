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

import 'dart:convert';
import 'package:flutter/services.dart';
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
      // 从 FlutterLocalization 获取当前语言的翻译
      final localization = FlutterLocalization.instance;
      final currentLocale = localization.currentLocale;
      
      if (currentLocale == null) {
        return key;
      }

      // 构建语言代码（如 'zh', 'en', 'zh_TW'）
      String languageCode = currentLocale.languageCode;
      if (currentLocale.countryCode != null && currentLocale.countryCode!.isNotEmpty) {
        languageCode = '${currentLocale.languageCode}_${currentLocale.countryCode}';
      }

      // 从缓存中获取翻译数据
      final translations = _TranslationCache.getTranslations(languageCode);
      
      if (translations != null && translations.containsKey(key)) {
        return translations[key]!;
      }

      // 如果找不到，返回 key 本身
      return key;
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
    // 尝试从当前语言获取翻译
    final localization = FlutterLocalization.instance;
    final currentLocale = localization.currentLocale;
    
    if (currentLocale == null) {
      return key;
    }

    // 构建语言代码
    String languageCode = currentLocale.languageCode;
    if (currentLocale.countryCode != null && currentLocale.countryCode!.isNotEmpty) {
      languageCode = '${currentLocale.languageCode}_${currentLocale.countryCode}';
    }

    // 从缓存中获取翻译数据
    final translations = _TranslationCache.getTranslations(languageCode);
    
    if (translations != null && translations.containsKey(key)) {
      return translations[key]!;
    }

    return key;
  } catch (e) {
    return key;
  }
}

/// 翻译缓存管理器
///
/// 负责加载和缓存 JSON 翻译文件，避免重复读取
class _TranslationCache {
  static final Map<String, Map<String, String>> _cache = {};
  static final Set<String> _loading = {};

  /// 获取指定语言的翻译数据
  static Map<String, String>? getTranslations(String languageCode) {
    // 如果已缓存，直接返回
    if (_cache.containsKey(languageCode)) {
      return _cache[languageCode];
    }

    // 如果正在加载，返回 null（异步加载完成后会更新缓存）
    if (_loading.contains(languageCode)) {
      return null;
    }

    // 开始异步加载
    _loadTranslations(languageCode);
    return null;
  }

  /// 异步加载翻译文件
  static Future<void> _loadTranslations(String languageCode) async {
    if (_loading.contains(languageCode)) {
      return;
    }

    _loading.add(languageCode);

    try {
      // 映射语言代码到文件名
      String fileName = _getFileName(languageCode);
      String path = 'assets/i18n/$fileName';

      // 读取 JSON 文件
      String jsonString = await rootBundle.loadString(path);
      Map<String, dynamic> jsonMap = json.decode(jsonString);

      // 转换为 Map<String, String>
      Map<String, String> translations = {};
      jsonMap.forEach((key, value) {
        if (value is String) {
          translations[key] = value;
        }
      });

      // 缓存结果
      _cache[languageCode] = translations;
    } catch (e) {
      // 加载失败，记录错误但不抛出异常
      print('Failed to load translations for $languageCode: $e');
    } finally {
      _loading.remove(languageCode);
    }
  }

  /// 将语言代码映射到文件名
  static String _getFileName(String languageCode) {
    // 处理特殊情况
    switch (languageCode) {
      case 'zh':
        return 'zh.json';
      case 'zh_CN':
        return 'zh.json';
      case 'zh_TW':
        return 'zh_TW.json';
      case 'zh_HK':
        return 'zh_HK.json';
      case 'en':
        return 'en.json';
      case 'ja':
        return 'ja.json';
      case 'ko':
        return 'ko.json';
      case 'vi':
        return 'vi.json';
      case 'th':
        return 'th.json';
      case 'ru':
        return 'ru.json';
      case 'es':
        return 'es.json';
      case 'pt':
        return 'pt.json';
      default:
        return '$languageCode.json';
    }
  }

  /// 预加载所有语言的翻译（可选，用于提升性能）
  static Future<void> preloadAll() async {
    final languages = [
      'zh', 'zh_TW', 'zh_HK', 'en', 'ja', 'ko', 
      'vi', 'th', 'ru', 'es', 'pt'
    ];

    await Future.wait(languages.map(_loadTranslations));
  }
}
