/// 国际化配置 - 集成 flutter_localization
///
/// 对应原项目：values/strings.xml, values-zh/strings.xml 等
///
/// 功能：
/// - 配置多语言支持（使用 JSON Asset 方式）
/// - 提供本地化代理
/// - 支持中文、英文等 8 种语言
/// - 按需加载语言数据（由 flutter_localization 自动管理）
library;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:intl/intl.dart';

/// 语言资源路径常量
class AppLocaleAssets {
  static const String en = 'assets/i18n/en.json';
  static const String zh = 'assets/i18n/zh.json';
  static const String zhTW = 'assets/i18n/zh_TW.json';
  static const String ja = 'assets/i18n/ja.json';
  static const String ko = 'assets/i18n/ko.json';
  static const String vi = 'assets/i18n/vi.json';
  static const String th = 'assets/i18n/th.json';
  static const String ru = 'assets/i18n/ru.json';
}

/// 国际化配置
class AppLocalizationsConfig {
  /// 支持的語言列表（对齐原项目 res/values-* 目录）
  static const List<Locale> supportedLocales = [
    Locale('en'), // 英语
    Locale('zh'), // 简体中文
    Locale('zh', 'TW'), // 繁体中文
    Locale('ja'), // 日语
    Locale('ko'), // 韩语
    Locale('vi'), // 越南语
    Locale('th'), // 泰语
    Locale('ru'), // 俄语
  ];

  /// 本地化代理
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates = [
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ];

  /// 获取默认语言
  static Locale get defaultLocale => const Locale('en');

  /// 初始化 flutter_localization（必须在 StatefulWidget 的 initState 中调用）
  ///
  /// [defaultLocale] 默认语言
  ///
  /// 注意：此方法会立即配置语言源，JSON 资源会按需加载
  static void init({Locale defaultLocale = const Locale('en')}) {
    final localization = FlutterLocalization.instance;

    // 配置所有语言的 JSON 文件路径
    // flutter_localization 会自动按需加载和缓存
    localization.init(
      initLanguageCode: defaultLocale.languageCode,
      source: LocalizationSource.jsonAsset,
      jsonLocales: const [
        JsonLocale('en', AppLocaleAssets.en),
        JsonLocale('zh', AppLocaleAssets.zh),
        JsonLocale('zh_TW', AppLocaleAssets.zhTW),
        JsonLocale('ja', AppLocaleAssets.ja),
        JsonLocale('ko', AppLocaleAssets.ko),
        JsonLocale('vi', AppLocaleAssets.vi),
        JsonLocale('th', AppLocaleAssets.th),
        JsonLocale('ru', AppLocaleAssets.ru),
      ],
    );

    // 设置 intl 的默认 locale
    Intl.defaultLocale =
        '${defaultLocale.languageCode}_${defaultLocale.countryCode ?? ''}';
  }

  /// 切换语言（对齐原项目 PreferKey.language 变更后的重启逻辑）
  ///
  /// [languageCode] 语言代码（如 'zh', 'en'）
  ///
  /// 注意：调用此方法后会自动触发 onTranslatedLanguage 回调
  /// 需要在 main.dart 中设置回调并调用 setState() 重建 UI
  static void changeLanguage(String languageCode) {
    // 使用 flutter_localization 切换语言（会自动处理加载和缓存）
    FlutterLocalization.instance.translate(languageCode);

    // 更新 intl 的默认 locale（保持日期/数字格式化同步）
    Intl.defaultLocale = languageCode;
  }

  /// 格式化日期（使用 intl）
  static String formatDate(DateTime date, {String pattern = 'yyyy-MM-dd'}) {
    return DateFormat(pattern, Intl.defaultLocale).format(date);
  }

  /// 格式化数字（使用 intl）
  static String formatNumber(num number, {int decimalDigits = 0}) {
    return NumberFormat.decimalPatternDigits(
      locale: Intl.defaultLocale,
      decimalDigits: decimalDigits,
    ).format(number);
  }
}
