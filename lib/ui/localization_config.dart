/// 国际化配置 - 集成 flutter_localizations
///
/// 对应原项目：values/strings.xml, values-zh/strings.xml 等
///
/// 功能：
/// - 配置多语言支持
/// - 提供本地化代理
/// - 支持中文、英文等语言
library;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

/// 国际化配置
class AppLocalizationsConfig {
  /// 支持的語言列表
  static const List<Locale> supportedLocales = [
    Locale('zh', 'CN'), // 简体中文
    Locale('zh', 'TW'), // 繁体中文
    Locale('en', 'US'), // 英语
    // TODO: 添加更多语言
    // Locale('ja', 'JP'), // 日语
    // Locale('ko', 'KR'), // 韩语
  ];

  /// 本地化代理
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates = [
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    // TODO: 添加自定义的 AppLocalizations.delegate
    // AppLocalizations.delegate,
  ];

  /// 获取默认语言
  static Locale get defaultLocale => const Locale('zh', 'CN');

  /// 根据语言代码获取 Locale
  static Locale getLocale(String languageCode, [String? countryCode]) {
    return Locale(languageCode, countryCode);
  }
}
