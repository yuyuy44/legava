/// 国际化配置 - 集成 flutter_localization
///
/// 对应原项目：values/strings.xml, values-zh/strings.xml 等
///
/// 功能：
/// - 配置多语言支持（使用 JSON Asset 方式）
/// - 提供本地化代理
/// - 支持中文、英文等 8 种语言（对齐原项目 res/values-* 目录）
/// - 按需加载语言数据（由 flutter_localization 自动管理）
library;

import 'dart:ui' show PlatformDispatcher;

// 同名类会歧义：主导入 hide，用别名取新包 delegate；
// flutter_localizations 的同名类已弃用且提供旧 flutter/material 类型。
import 'package:cupertino_ui/cupertino_ui.dart'
    hide GlobalCupertinoLocalizations;
import 'package:cupertino_ui/cupertino_ui.dart' as cupertino_ui
    show GlobalCupertinoLocalizations;
import 'package:material_ui/material_ui.dart'
    hide GlobalMaterialLocalizations;
import 'package:material_ui/material_ui.dart' as material_ui
    show GlobalMaterialLocalizations;
import 'package:flutter_localization/flutter_localization.dart';
import 'package:intl/intl.dart';

/// 语言资源路径常量
///
/// 对齐原项目 res/values-* 目录：
/// - values(默认英文) → en.json
/// - values-zh → zh.json
/// - values-zh-rTW → zh_TW.json
/// - values-zh-rHK → zh_HK.json
/// - values-vi → vi.json
/// - values-pt-rBR → pt.json
/// - values-es-rES → es.json
/// - values-ja-rJP → ja.json
class AppLocaleAssets {
  static const String en = 'assets/i18n/en.json';
  static const String zh = 'assets/i18n/zh.json';
  static const String zhTW = 'assets/i18n/zh_TW.json';
  static const String zhHK = 'assets/i18n/zh_HK.json';
  static const String ja = 'assets/i18n/ja.json';
  static const String vi = 'assets/i18n/vi.json';
  static const String pt = 'assets/i18n/pt.json';
  static const String es = 'assets/i18n/es.json';
}

/// 国际化配置
class AppLocalizationsConfig {
  /// 支持的語言列表（对齐原项目 res/values-* 目录）
  static const List<Locale> supportedLocales = [
    Locale('en'), // 英语（默认，对应 values/）
    Locale('zh'), // 简体中文（对应 values-zh/）
    Locale('zh', 'TW'), // 繁体中文-台湾（对应 values-zh-rTW/）
    Locale('zh', 'HK'), // 繁体中文-香港（对应 values-zh-rHK/）
    Locale('ja'), // 日语（对应 values-ja-rJP/）
    Locale('vi'), // 越南语（对应 values-vi/）
    Locale('pt'), // 葡萄牙语-巴西（对应 values-pt-rBR/）
    Locale('es'), // 西班牙语-西班牙（对应 values-es-rES/）
  ];

  /// 旧 delegate 提供的是 flutter/material 类型，material_ui 的 MaterialApp
  /// 只自带英文默认值，不补这两个 delegate 非英语系统文案会退回英文。
  static const List<LocalizationsDelegate<dynamic>> materialUiDelegates = [
    material_ui.GlobalMaterialLocalizations.delegate,
    cupertino_ui.GlobalCupertinoLocalizations.delegate,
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

    // 初始语言代码需带上地区（如 zh_TW / zh_HK），否则 zh_TW 会退化成 zh，
    // 启动时加载的是简体而 locale 却是繁体，两者不一致。
    // 未注册的地区组合则回退到纯语言代码。
    var initCode = defaultLocale.languageCode;
    final countryCode = defaultLocale.countryCode;
    if (countryCode != null && countryCode.isNotEmpty) {
      final tag = '${defaultLocale.languageCode}_$countryCode';
      if (_registeredLanguageCodes.contains(tag)) initCode = tag;
    }
    if (!_registeredLanguageCodes.contains(initCode)) {
      initCode = defaultLocale.languageCode;
    }

    // 配置所有语言的 JSON 文件路径（对齐原项目 res/values-* 目录）
    // flutter_localization 会自动按需加载和缓存
    localization.init(
      initLanguageCode: initCode,
      source: LocalizationSource.jsonAsset,
      jsonLocales: const [
        JsonLocale('en', AppLocaleAssets.en),
        JsonLocale('zh', AppLocaleAssets.zh),
        JsonLocale('zh_TW', AppLocaleAssets.zhTW),
        JsonLocale('zh_HK', AppLocaleAssets.zhHK),
        JsonLocale('ja', AppLocaleAssets.ja),
        JsonLocale('vi', AppLocaleAssets.vi),
        JsonLocale('pt', AppLocaleAssets.pt),
        JsonLocale('es', AppLocaleAssets.es),
      ],
    );

    // 设置 intl 的默认 locale。
    // 注意原先拼成 '${languageCode}_${countryCode ?? ''}'，当 countryCode
    // 为 null 会得到 'zh_' 这类尾部带下划线的非法值，故仅在有地区时才拼接。
    final cc = defaultLocale.countryCode;
    Intl.defaultLocale = (cc != null && cc.isNotEmpty)
        ? '${defaultLocale.languageCode}_$cc'
        : defaultLocale.languageCode;
  }

  /// 已注册给 flutter_localization 的语言代码（与 [init] 中的 jsonLocales 一致）
  static const Set<String> _registeredLanguageCodes = {
    'en',
    'zh',
    'zh_TW',
    'zh_HK',
    'ja',
    'vi',
    'pt',
    'es',
  };

  /// 把设置项里的语言代码规范化为 flutter_localization 注册的代码
  ///
  /// 设置项沿用原项目 Android 资源目录命名（values-zh-rTW → 'zh_rTW'），
  /// 而 [init] 注册给 flutter_localization 的是 'zh_TW'，两者不一致。
  /// 直接透传会让 translate() 在内部列表中找不到元素并抛出
  /// `StateError (Bad state: No element)`——即切换「简体/繁体中文」时崩溃的原因。
  static String _normalizeLanguageCode(String code) {
    switch (code) {
      case 'zh_rCN':
        return 'zh';
      case 'zh_rTW':
        return 'zh_TW';
      case 'zh_rHK':
        return 'zh_HK';
      default:
        return code;
    }
  }

  /// 切换语言（对齐原项目 PreferKey.language 变更后的重启逻辑）
  ///
  /// [languageCode] 设置项中的语言代码（'auto' / 'zh' / 'zh_rTW' / 'en' …）
  ///
  /// 注意：调用此方法后会自动触发 onTranslatedLanguage 回调
  /// 需要在 main.dart 中设置回调并调用 setState() 重建 UI
  /// 解析「跟随系统」(auto) 对应的实际语言代码
  ///
  /// 读取系统语言并匹配已注册语言；未命中则回退到默认语言。
  /// 交由本方法处理，可避免调用方把 auto 写死成某个具体语言。
  static String _resolveAutoLanguageCode() {
    final system = PlatformDispatcher.instance.locale;
    // 先尝试精确匹配「语言_地区」（如 zh_TW / zh_HK）
    final countryCode = system.countryCode;
    if (countryCode != null && countryCode.isNotEmpty) {
      final tag = '${system.languageCode}_$countryCode';
      if (_registeredLanguageCodes.contains(tag)) return tag;
    }
    if (_registeredLanguageCodes.contains(system.languageCode)) {
      return system.languageCode;
    }
    return defaultLocale.languageCode;
  }

  static void changeLanguage(String languageCode) {
    var code = languageCode;
    // 'auto' 在这里解析为系统语言，调用方无需（也不应）自行写死
    if (code == 'auto' || code.isEmpty) {
      code = _resolveAutoLanguageCode();
    }
    code = _normalizeLanguageCode(code);
    // 兜底：万一传入未注册的代码，回退到默认语言而不是抛异常
    if (!_registeredLanguageCodes.contains(code)) {
      code = defaultLocale.languageCode;
    }

    // 使用 flutter_localization 切换语言（会自动处理加载和缓存）
    FlutterLocalization.instance.translate(code);

    // 更新 intl 的默认 locale（保持日期/数字格式化同步）
    Intl.defaultLocale = code;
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
